"""Puts ByteBrew's SDK files into the extension of YOUR game, or takes them out again. GMByteBrew holds no ByteBrew file:
ByteBrew's terms do not allow sharing them, so each developer downloads them from ByteBrew and accepts the terms.

    python add_bytebrew_sdk.py <extension folder> --aar <bytebrewlibrary-native.aar> --ios <ByteBrew.xcframework or its .zip>
    python add_bytebrew_sdk.py <extension folder> --remove

<extension folder>: your game's extensions/GMByteBrew. Either --aar or --ios may be left out.
  Android: the .aar goes to AndroidSource/libs-aar/, which the build takes as it is.
  iOS: the xcframework is packed as iOSSourceFromMac/ByteBrew.zip and named in GMByteBrew.yy (embedded: it is a dynamic
  framework). Close GameMaker before you run this, or it may write its own copy of the .yy over it.
Downloads: https://github.com/ByteBrewIO/ByteBrewAndroidSDK and https://github.com/ByteBrewIO/ByteBrewiOSSDK"""
import json, os, re, shutil, sys, tempfile, zipfile

NAME = "ByteBrew.xcframework"


def fail(text):
    print("error:", text)
    sys.exit(1)


def load_yy(path):
    return json.loads(re.sub(r",(\s*[}\]])", r"\1", open(path, encoding="utf-8").read()))


def save_yy(path, d):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(d, f, indent=2)
        f.write("\n")


def entry():
    return {"$GMExtensionFrameworkEntry": "", "%Name": NAME, "embed": 1, "name": NAME, "resourceType": "GMExtensionFrameworkEntry",
            "resourceVersion": "2.0", "weakReference": False}


def add_ios(ext, source, yy):
    zip_path = os.path.join(ext, "iOSSourceFromMac", "ByteBrew.zip")
    os.makedirs(os.path.dirname(zip_path), exist_ok=True)
    with tempfile.TemporaryDirectory() as w:
        if source.lower().endswith(".zip"):
            with zipfile.ZipFile(source) as z:
                z.extractall(w)
            found = [os.path.join(r, d) for r, ds, _ in os.walk(w) for d in ds if d == NAME]
            if not found:
                fail(f"{source} has no {NAME}")
            source = found[0]
        if os.path.basename(source.rstrip("/\\")) != NAME or not os.path.isdir(source):
            fail(f"--ios must be the folder {NAME} (or a .zip with it)")
        with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
            for r, _, files in os.walk(source):
                for f in files:
                    full = os.path.join(r, f)
                    rel = os.path.relpath(full, os.path.dirname(source)).replace("\\", "/")
                    if os.path.islink(full):  # frameworks keep their links (Versions/Current)
                        info = zipfile.ZipInfo(rel)
                        info.external_attr = 0o120777 << 16
                        z.writestr(info, os.readlink(full))
                    else:
                        z.write(full, rel)
    d = load_yy(yy)
    entries = [e for e in d.get("iosThirdPartyFrameworkEntries", []) if e.get("name") != NAME]
    d["iosThirdPartyFrameworkEntries"] = entries + [entry()]
    save_yy(yy, d)
    print("iOS:", zip_path, "and", NAME, "in", os.path.basename(yy))


def main():
    args = sys.argv[1:]
    if not args or args[0].startswith("-"):
        print(__doc__)
        sys.exit(2)
    ext = args[0]
    yy = os.path.join(ext, "GMByteBrew.yy")
    if not os.path.isfile(yy):
        fail(f"{ext} is not an extensions/GMByteBrew folder (no GMByteBrew.yy)")
    opts = {}
    i = 1
    while i < len(args):
        if args[i] == "--remove":
            opts["remove"] = True
            i += 1
        elif args[i] in ("--aar", "--ios") and i + 1 < len(args):
            opts[args[i][2:]] = args[i + 1]
            i += 2
        else:
            fail("unknown argument " + args[i])
    libs = os.path.join(ext, "AndroidSource", "libs-aar")
    if opts.get("remove"):
        for f in os.listdir(libs) if os.path.isdir(libs) else []:
            if f.lower().endswith((".aar", ".jar")):
                os.remove(os.path.join(libs, f))
                print("removed", f)
        z = os.path.join(ext, "iOSSourceFromMac", "ByteBrew.zip")
        if os.path.isfile(z):
            os.remove(z)
            print("removed ByteBrew.zip")
        d = load_yy(yy)
        d["iosThirdPartyFrameworkEntries"] = [e for e in d.get("iosThirdPartyFrameworkEntries", []) if e.get("name") != NAME]
        save_yy(yy, d)
        return
    if not opts:
        fail("give --aar, --ios or --remove")
    if "aar" in opts:
        if not opts["aar"].lower().endswith(".aar") or not os.path.isfile(opts["aar"]):
            fail("--aar must be ByteBrew's .aar file")
        os.makedirs(libs, exist_ok=True)
        shutil.copy2(opts["aar"], libs)
        print("Android:", os.path.join(libs, os.path.basename(opts["aar"])))
    if "ios" in opts:
        add_ios(ext, opts["ios"], yy)
    print("Done. Build for Android or iOS: bytebrew_is_sdk_in_build() is now true there.")


main()
