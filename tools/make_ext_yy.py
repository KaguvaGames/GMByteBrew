"""Writes extensions/GMByteBrew/GMByteBrew.yy: the options, what they put into Gradle and the manifest, and the HTML5 file
GMByteBrew.js, which mirrors every function of the .ext (externalName gmbb_js_<name>). The .ext's function list is
extgen's: it is kept as it is.
Run after every extgen run (tools/extgen_on_mac.sh does) and when the options change:  python tools/make_ext_yy.py"""
import copy, json, os, re, sys, uuid
sys.dont_write_bytecode = True

N = "GMByteBrew"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
YY = os.path.join(ROOT, "source", N + "_gml", "extensions", N, N + ".yy")
AD_ID, REFERRER, FIREBASE_MESSAGING = "17.0.0", "2.2", "23.0.0"   # the versions ByteBrew's Android guide names
IOS, ANDROID, HTML5 = 4, 8, 32

old = json.loads(re.sub(r",(\s*[}\]])", r"\1", open(YY, encoding="utf-8").read()))
funcs = next((f["functions"] for f in old.get("files", []) if f["filename"] == N + ".ext"), [])
third = [e for e in old.get("iosThirdPartyFrameworkEntries", []) if e["name"] != N + ".xcframework"]  # tools/add_bytebrew_sdk.py adds ByteBrew's

BOOL, STRING, LABEL = 0, 2, 5


def opt(name, kind, default, display, desc=""):
    return {"$GMExtensionOption": "", "%Name": name, "defaultValue": default, "description": desc, "displayName": display,
            "exportToINI": False, "extensionId": None, "guid": str(uuid.uuid5(uuid.NAMESPACE_URL, "gmbytebrew-option-" + name)),
            "hidden": False, "listItems": [], "name": name, "optType": kind, "resourceType": "GMExtensionOption",
            "resourceVersion": "2.0"}


def label(name, text):
    return opt("__label_" + name, LABEL, "", text)


options = [
    label("keys", "YOUR GAME IN BYTEBREW'S DASHBOARD (Game Settings: one game ID and SDK key per platform)"),
    opt("GameIdAndroid", STRING, "", "Android game ID", "Empty: give game_id to bytebrew_start."),
    opt("KeyAndroid", STRING, "", "Android SDK key", "Empty: give sdk_key to bytebrew_start."),
    opt("GameIdIOS", STRING, "", "iOS game ID"),
    opt("KeyIOS", STRING, "", "iOS SDK key"),
    opt("GameIdWeb", STRING, "", "Web game ID", "For HTML5 builds (CrazyGames and other web portals)."),
    opt("KeyWeb", STRING, "", "Web SDK key"),
    label("web", "HTML5"),
    opt("WebSdkUrl", STRING, "ByteBrewSDK.js", "Web SDK file",
        "Where the game loads ByteBrew's web SDK from: a file of the game's Included Files (ByteBrewSDK.js of npm bytebrew-web-sdk), or a full https address."),
    label("android", "ANDROID"),
    opt("AndroidPush", BOOL, "False", "Push notifications",
        "Adds Firebase Cloud Messaging and the POST_NOTIFICATIONS permission, for bytebrew_start_push. Needs your google-services.json (see the guide)."),
    opt("AndroidRemoveAdId", BOOL, "False", "Remove the advertising ID permission",
        "Takes com.google.android.gms.permission.AD_ID out of the game, for games made for children. It takes it from every other library too."),
]
O = "${YYEXTOPT_" + N + "_"


def when(option, text):
    return f"<toExpand condition='{O}{option}}}'>\n{text}\n</toExpand>\n"


gradle = (f"implementation 'com.google.android.gms:play-services-ads-identifier:{AD_ID}'\n"
          f"implementation 'com.android.installreferrer:installreferrer:{REFERRER}'\n"
          "implementation fileTree(dir: 'libs-aar', include: ['*.aar', '*.jar'])\n"
          + when("AndroidPush", f"implementation 'com.google.firebase:firebase-messaging:{FIREBASE_MESSAGING}'"))
android = f"""
<YYAndroidGradleDependencies>
{gradle}</YYAndroidGradleDependencies>

<YYAndroidManifestManifestInject>
{when("AndroidRemoveAdId", '<uses-permission android:name="com.google.android.gms.permission.AD_ID" tools:node="remove"/>')}{when("AndroidPush", '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>')}</YYAndroidManifestManifestInject>
"""


def fw(name, weak=False, embed=0):
    return {"$GMExtensionFrameworkEntry": "", "%Name": name, "embed": embed, "name": name, "resourceType": "GMExtensionFrameworkEntry",
            "resourceVersion": "2.0", "weakReference": weak}


def js_file(name, functions):
    return {"$GMExtensionFile": "v1", "%Name": "", "constants": [], "copyToTargets": HTML5, "filename": name, "final": "",
            "functions": functions, "init": "", "kind": 5, "name": "", "origname": "", "ProxyFiles": [],
            "resourceType": "GMExtensionFile", "resourceVersion": "2.0", "uncompress": False, "usesRunnerInterface": False}


web = []
for f in funcs:
    g = copy.deepcopy(f)
    g["externalName"] = "gmbb_js_" + f["name"].lstrip("_")
    g["kind"] = 5
    web.append(g)
if funcs and not any(f["name"] == "__" + N + "_invocation_handler" for f in funcs):
    sys.exit("the invocation handler is missing from the .ext: run extgen first")

d = {
    "$GMExtension": "", "%Name": N, "androidactivityinject": None, "androidclassname": N,
    "androidcodeinjection": android.replace("\n", "\r\n"), "androidinject": None, "androidmanifestinject": None,
    "androidPermissions": ["android.permission.INTERNET", "android.permission.ACCESS_NETWORK_STATE"], "androidProps": True,
    "androidsourcedir": "", "author": "Kaguva Games", "classname": N, "copyToTargets": IOS | ANDROID | HTML5,
    "description": "Game analytics, remote configs and A/B tests with ByteBrew for Android, iOS and HTML5 (CrazyGames). Not made or endorsed by ByteBrew.",
    "exportToGame": True, "extensionVersion": "1.0.0",
    "files": [{"$GMExtensionFile": "v1", "%Name": "", "constants": [], "copyToTargets": IOS | ANDROID, "filename": N + ".ext", "final": "",
               "functions": funcs, "init": "", "kind": 4, "name": "", "origname": "", "ProxyFiles": [],
               "resourceType": "GMExtensionFile", "resourceVersion": "2.0", "uncompress": False, "usesRunnerInterface": False},
              js_file(N + ".js", web)],
    "gradleinject": None, "hasConvertedCodeInjection": True, "helpfile": "", "HTML5CodeInjection": "", "html5Props": True,
    "IncludedResources": [], "installdir": "", "iosCocoaPodDependencies": "", "iosCocoaPods": "",
    "ioscodeinjection": "", "iosdelegatename": "", "iosplistinject": "", "iosProps": True,
    "iosSystemFrameworkEntries": [fw("Security.framework", True), fw("AdSupport.framework", True), fw("AdServices.framework", True),
                                  fw("UserNotifications.framework", True)],
    "iosThirdPartyFrameworkEntries": [fw(N + ".xcframework")] + third,
    "license": "", "maccompilerflags": "", "maclinkerflags": "", "macsourcedir": "", "name": N, "options": options,
    "optionsFile": "options.json", "packageId": "", "parent": {"name": N, "path": "folders/" + N + ".yy"}, "productId": "",
    "resourceType": "GMExtension", "resourceVersion": "2.0", "sourcedir": "", "supportedTargets": -1, "tvosclassname": None,
    "tvosCocoaPodDependencies": "", "tvosCocoaPods": "", "tvoscodeinjection": "", "tvosdelegatename": None,
    "tvosmaccompilerflags": "", "tvosmaclinkerflags": "", "tvosplistinject": None, "tvosProps": False,
    "tvosSystemFrameworkEntries": [], "tvosThirdPartyFrameworkEntries": [],
}
with open(YY, "w", encoding="utf-8", newline="\n") as f:
    json.dump(d, f, indent=2)
    f.write("\n")
print("wrote", YY, len(funcs), "functions", len(options), "options")
