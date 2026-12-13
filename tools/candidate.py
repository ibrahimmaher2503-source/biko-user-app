"""Validate only public mobile values before packaging. Never echo values."""
import json
import os
from pathlib import Path
from urllib.parse import urlsplit

def validate(env):
    keys = set("SUPABASE_URL SUPABASE_PUBLISHABLE_KEY FIREBASE_API_KEY FIREBASE_APP_ID FIREBASE_MESSAGING_SENDER_ID FIREBASE_PROJECT_ID BIKO_SUPPORT_URL BIKO_PRIVACY_URL BIKO_DELETE_URL".split())
    if env["PLATFORM"] == "ios":
        keys.add("FIREBASE_IOS_BUNDLE_ID")
    config = json.loads(env["CONFIG"])
    if set(config) != keys or any(not isinstance(v, str) or not v.strip() for v in config.values()):
        raise ValueError("Incorrect public configuration fields")
    for key in keys:
        if key.endswith("_URL"):
            url = urlsplit(config[key])
            if url.scheme != "https" or not url.hostname or url.username or url.password:
                raise ValueError(key)
    if not config["SUPABASE_PUBLISHABLE_KEY"].startswith("sb_publishable_"):
        raise ValueError("Expected a publishable Supabase key")
    if urlsplit(config["SUPABASE_URL"]).hostname != env["EXPECTED_HOST"]:
        raise ValueError("Supabase project mismatch")
    if ":" + env["PLATFORM"] + ":" not in config["FIREBASE_APP_ID"]:
        raise ValueError("Firebase platform mismatch")
    if env["PLATFORM"] == "ios" and config["FIREBASE_IOS_BUNDLE_ID"] != "com.biko.userApp":
        raise ValueError("Firebase bundle mismatch")
    return config

if __name__ == "__main__":
    target = Path(os.environ["RUNNER_TEMP"]) / "mobile.json"
    target.write_text(json.dumps(validate(os.environ)))
