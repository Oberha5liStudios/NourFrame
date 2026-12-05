"""Create a personal NourFrame login through the configured Keycloak realm."""
import getpass
import json
from pathlib import Path
import subprocess
import sys


def main():
    if not sys.stdin.isatty():
        sys.exit("Run this command in the interactive Droplet console.")
    email = input("Email for your personal NourFrame login: ").strip()
    if not email or "@" not in email:
        sys.exit("Enter the email address you want to use to sign in.")
    password = getpass.getpass("Choose your NourFrame password (typing is hidden): ")
    if not password or password != getpass.getpass("Confirm your NourFrame password: "):
        sys.exit("Passwords must be nonempty and match. Run the command again.")
    return subprocess.run(
        ["docker", "compose", "run", "--rm", "-T", "--no-deps", "identity-setup", "--create-mobile-user"],
        cwd=Path(__file__).resolve().parents[1],
        input=json.dumps({"email": email, "password": password}),
        text=True,
    ).returncode


if __name__ == "__main__":
    sys.exit(main())
