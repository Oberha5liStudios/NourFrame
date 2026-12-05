"""Create the private configuration for a first-time IPv4 deployment."""
import argparse
import base64
import os
from ipaddress import IPv4Address
from pathlib import Path
import re
import secrets
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ip", type=IPv4Address)
    ip = parser.parse_args().ip
    if not ip.is_global or ip.is_multicast:
        parser.error("Enter the Droplet's public IPv4 address.")
    root = Path(__file__).resolve().parents[1]
    destination = root / ".env"
    if destination.exists():
        parser.exit(1, "An .env file already exists. Its settings were preserved.\n")

    recipient = input("Paste the public backup recipient from your Mac (age1...): ").strip()
    alphabet = "[023456789acdefghjklmnpqrstuvwxyz]"
    if not re.fullmatch(rf"(age1{alphabet}{{58}}|age1pq1{alphabet}{{1952}})", recipient):
        parser.error("Use the full public recipient printed by age-keygen -y.")
    email = input("Email for the public privacy contact and HTTPS certificate account: ").strip()
    if not re.fullmatch(r"[A-Za-z0-9_+.-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}", email):
        parser.error("Enter a valid contact email.")

    origin = f"https://{ip}"
    settings = dict(
        NODE_ENV="production", AUTH_DEV_BYPASS="false", CORS_ORIGINS=origin,
        CADDY_CONFIG_FILE="./infrastructure/caddy/Caddyfile.ip",
        API_DOMAIN=str(ip), AUTH_DOMAIN=str(ip), MCP_DOMAIN=str(ip),
        KEYCLOAK_ISSUER=f"{origin}/realms/healthos", MCP_RESOURCE_URL=f"{origin}/mcp",
        ACME_EMAIL=email, PRIVACY_CONTACT_EMAIL=email, BACKUP_AGE_RECIPIENT=recipient,
        REDIS_URL="redis://redis:6379", S3_ENDPOINT="http://minio:9000",
        MINIO_ROOT_USER="nourframe-storage-admin", S3_ACCESS_KEY="nourframe-app",
        HEVY_ENCRYPTION_KEY=base64.b64encode(secrets.token_bytes(32)).decode("ascii"),
    )
    for key in ("POSTGRES_PASSWORD", "NOURFRAME_RUNTIME_PASSWORD", "NOURFRAME_IDENTITY_PASSWORD",
                "S3_SECRET_KEY", "MINIO_ROOT_PASSWORD", "KEYCLOAK_ADMIN_PASSWORD",
                "KEYCLOAK_ERASURE_CLIENT_SECRET"):
        settings[key] = secrets.token_hex(32)
    settings["DATABASE_URL"] = f"postgresql://healthos:{settings['POSTGRES_PASSWORD']}@postgres:5432/healthos"
    settings["APP_DATABASE_URL"] = f"postgresql://nourframe_runtime:{settings['NOURFRAME_RUNTIME_PASSWORD']}@postgres:5432/healthos"

    lines = (root / ".env.example").read_text().splitlines()
    for i, line in enumerate(lines):
        key = line.partition("=")[0]
        if key in settings:
            lines[i] = f"{key}={settings.pop(key)}"
    lines.extend(f"{key}={value}" for key, value in settings.items())
    # Publish the complete mode-0600 file only if the destination is still absent.
    with tempfile.NamedTemporaryFile(mode="w", dir=root, prefix=".env.") as temp:
        temp.write("\n".join(lines) + "\n")
        temp.flush()
        os.link(temp.name, destination)
    print("Created private deployment configuration.")


if __name__ == "__main__":
    main()
