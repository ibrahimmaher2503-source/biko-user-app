# Manual candidate builds

Use Candidate build on main. Configure separate staging and production GitHub environments with protected access. Set BIKO_SUPABASE_HOST to the exact expected hostname. Provide ANDROID_CONFIG_JSON or IOS_CONFIG_JSON with exactly the public fields in tools/candidate.py. Use the matching platform Maps key and the Android upload keystore secrets listed in the workflow. Never put signing or service credentials in mobile JSON. Set BIKO_SHARED_KEY for dependency resolution.

Only private repositories retain an AAB for three days. Public CI verifies and discards it. Build locally for private distribution. The iOS job only compiles unsigned. Archive and validate with the approved team and provisioning profile before TestFlight. Check that the run number exceeds previous store builds. This workflow does not publish.

Verification mode compiles iOS without signing or builds an Android arm64 smoke bundle with a disposable signer and no hosted configuration. It never uploads an artifact. It is not a store build.
