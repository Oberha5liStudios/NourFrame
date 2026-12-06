#!/usr/bin/env python3
"""Switch the existing NourFrame IP deployment to its permanent OAuth issuer."""
import ipaddress
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
STATE = ROOT / ".deploy"
SERVICES = ["caddy", "keycloak", "api", "mcp", "chatgpt-registration"]
ISSUER = "https://auth.nourframe.com/realms/healthos"
RESOURCE = "https://mcp.nourframe.com/mcp"


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def run(*args):
    subprocess.run(args, check=True)


def update_env(source, settings):
    lines = []
    for line in source.splitlines():
        key = line.partition("=")[0]
        if key in settings:
            continue
        lines.append(line)
    return "\n".join([*lines, *(f"{key}={value}" for key, value in settings.items())]) + "\n"


def switch():
    os.chdir(ROOT)
    os.umask(0o077)
    STATE.mkdir(exist_ok=True)
    # Share the deployment script's lock. It also guards the final .env replacement.
    lock = STATE / "lock"
    lock.mkdir()
    try:
        with tempfile.TemporaryDirectory(dir=STATE) as directory:
            perform(Path(directory))
    finally:
        lock.rmdir()


def perform(directory):
    compose = ["docker", "compose"]
    previous = json.loads(output(*compose, "config", "--format", "json"))["services"]
    edge = previous["caddy"]["environment"]
    effective_ip = str(ipaddress.IPv4Address(edge["CADDY_IP_ADDRESS"]))
    expected = ROOT / "infrastructure/caddy/Caddyfile.ip-domains"
    if not any(v.get("target") == "/etc/caddy/Caddyfile" and Path(v["source"]) == expected
               for v in previous["caddy"]["volumes"]):
        sys.exit("Run enable-domain-https.sh on the existing IP deployment first.")
    revision = output("git", "rev-parse", "--short=12", "HEAD")
    tag = "domain-" + revision
    cors = previous["api"]["environment"]["CORS_ORIGINS"].split(",")
    settings = {
        "API_DOMAIN": "api.nourframe.com", "AUTH_DOMAIN": "auth.nourframe.com", "MCP_DOMAIN": "mcp.nourframe.com",
        "CADDY_IP_ADDRESS": effective_ip, "KEYCLOAK_ISSUER": ISSUER, "MCP_RESOURCE_URL": RESOURCE,
        "MCP_TOKEN_AUDIENCE": RESOURCE, "NOURFRAME_DOMAIN_PLANNER": "true",
        "CORS_ORIGINS": ",".join(dict.fromkeys([*cors, "https://api.nourframe.com"])),
        "RELEASE_TAG": tag, "NOURFRAME_REGISTRATION_IMAGE": "",
    }
    # A third-party Hevy app may already have registered this precise callback.
    api = previous["api"]["environment"]
    if api.get("HEVY_CLIENT_ID") and api.get("HEVY_REDIRECT_URI"):
        settings["HEVY_REDIRECT_URI"] = api["HEVY_REDIRECT_URI"]
    if any(key in os.environ and os.environ[key] != value for key, value in settings.items()):
        sys.exit("Run from the Droplet console with deployment settings in .env instead of shell overrides.")
    envfile = ROOT / ".env"
    original = envfile.read_bytes()
    stage = directory / "domain.env"
    stage.write_text(update_env(original.decode(), settings))
    cmd = [*compose, "--env-file", str(stage)]
    run(*cmd, "config", "--quiet")

    # Save exactly which images are serving traffic, even if .env has an older default tag.
    images = {}
    for service in SERVICES:
        container = output(*compose, "ps", "-q", service)
        if not container:
            sys.exit(f"Expected a running {service} service before switching OAuth.")
        images[service] = {"image": output("docker", "inspect", "--format", "{{.Config.Image}}", container)}
    rollback_file = directory / "previous-images.json"
    rollback_file.write_text(json.dumps({"services": images}))
    restore = [*compose, "-f", "docker-compose.yml", "-f", str(rollback_file)]
    print("Preparing the planner image while the current deployment is running.", flush=True)
    run(*cmd, "build", "mcp")
    # Reuse the deployed API and worker binaries. Only the MCP service has new server code.
    for service in ["api", "worker"]:
        container = output(*compose, "ps", "-q", service)
        if container:
            run("docker", "tag", output("docker", "inspect", "--format", "{{.Image}}", container),
                f"nourframe-{service}:{tag}")
        else:
            run(*cmd, "build", service)
    run(*cmd, "run", "--rm", "-T", "--no-deps", "--entrypoint", "caddy", "caddy",
        "validate", "--adapter", "caddyfile", "--config", "/etc/caddy/Caddyfile")
    up = ["up", "-d", "--no-deps", "--no-build", "--wait", "--wait-timeout", "240", *SERVICES]
    print("Switching Keycloak, API and MCP to the permanent hostnames.", flush=True)
    try:
        run(*cmd, *up)
        run(*cmd, "run", "--rm", "-T", "--no-deps", "identity-setup", "--domain-planner")
        run(*cmd, "exec", "-T", "chatgpt-registration", "node", "/workspace/apps/mcp/chatgpt-registration.mjs", "--check")
        if envfile.read_bytes() != original:
            raise RuntimeError("The deployment .env changed during the switch.")
        os.replace(stage, envfile)
    except (Exception, KeyboardInterrupt):
        print("The switch did not finish. Restoring the previous service configuration.", file=sys.stderr)
        run(*restore, *up)
        raise


if __name__ == "__main__":
    try:
        switch()
    except FileExistsError:
        sys.exit("A deployment is already in progress.")
    except subprocess.CalledProcessError as error:
        sys.exit(f"Deployment command exited with status {error.returncode}.")
