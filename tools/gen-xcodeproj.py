#!/usr/bin/env python3
"""Writes Podfin.xcodeproj for running Podfin in the iOS Simulator (Xcode 9 / 10).

The Theos Makefile stays the device build. This project compiles the same
Sources/*.m for the simulator. Re-run after adding or removing a source file or a PNG in Resources/:

    python3 tools/gen-xcodeproj.py
"""
import hashlib
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FRAMEWORKS = ["UIKit", "Foundation", "AVFoundation", "MediaPlayer", "CoreMedia",
              "Security", "QuartzCore", "CoreGraphics"]

# The device Info.plist pins iPhoneOS and armv7; the Simulator app is i386/x86_64.
PLIST_SCRIPT = (
    'PLIST="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"\n'
    'if [ "${PLATFORM_NAME}" = "iphonesimulator" ]; then\n'
    '  /usr/libexec/PlistBuddy -c "Delete :UIRequiredDeviceCapabilities" "$PLIST" 2>/dev/null || true\n'
    '  /usr/libexec/PlistBuddy -c "Delete :CFBundleSupportedPlatforms" "$PLIST" 2>/dev/null || true\n'
    '  /usr/libexec/PlistBuddy -c "Add :CFBundleSupportedPlatforms array" '
    '-c "Add :CFBundleSupportedPlatforms:0 string iPhoneSimulator" "$PLIST"\n'
    'fi\n'
)


def oid(*parts):
    """Stable 24-hex-digit object id, so regenerating gives the same file."""
    return hashlib.md5("/".join(parts).encode()).hexdigest()[:24].upper()


def q(s):
    if s and all(c.isalnum() or c in "._/$" for c in s):
        return s
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def build_pbxproj(sources, resources=()):
    impl = [f for f in sources if f.endswith(".m")]
    proj, target, product = oid("project"), oid("target"), oid("product")
    main_group = oid("group", "main")
    src_group, res_group = oid("group", "Sources"), oid("group", "Resources")
    fw_group, prod_group = oid("group", "Frameworks"), oid("group", "Products")
    p_sources, p_frameworks = oid("phase", "sources"), oid("phase", "frameworks")
    p_resources, p_script = oid("phase", "resources"), oid("phase", "script")
    proj_cl, tgt_cl = oid("configlist", "project"), oid("configlist", "target")
    proj_dbg, proj_rel = oid("config", "pd"), oid("config", "pr")
    tgt_dbg, tgt_rel = oid("config", "td"), oid("config", "tr")
    plist_ref = oid("file", "Resources/Info.plist")
    ent_ref = oid("file", "entitlements.plist")
    make_ref = oid("file", "Makefile")

    o = []
    w = o.append
    w("// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n\tobjectVersion = 48;\n\tobjects = {\n")

    w("\n/* Begin PBXBuildFile section */\n")
    for f in impl:
        w(f"\t\t{oid('build', f)} /* {f} in Sources */ = {{isa = PBXBuildFile; fileRef = {oid('file', f)} /* {f} */; }};\n")
    for fw in FRAMEWORKS:
        w(f"\t\t{oid('build', fw)} /* {fw}.framework in Frameworks */ = {{isa = PBXBuildFile; fileRef = {oid('fw', fw)} /* {fw}.framework */; }};\n")
    for f in resources:
        w(f"\t\t{oid('build', 'res', f)} /* {f} in Resources */ = {{isa = PBXBuildFile; fileRef = {oid('file', 'Resources', f)} /* {f} */; }};\n")
    w("/* End PBXBuildFile section */\n")

    w("\n/* Begin PBXFileReference section */\n")
    w(f"\t\t{product} /* Podfin.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Podfin.app; sourceTree = BUILT_PRODUCTS_DIR; }};\n")
    for f in sources:
        kind = "sourcecode.c.objc" if f.endswith(".m") else "sourcecode.c.h"
        w(f"\t\t{oid('file', f)} /* {f} */ = {{isa = PBXFileReference; lastKnownFileType = {kind}; path = {q(f)}; sourceTree = \"<group>\"; }};\n")
    w(f"\t\t{plist_ref} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = \"<group>\"; }};\n")
    for f in resources:
        w(f"\t\t{oid('file', 'Resources', f)} /* {f} */ = {{isa = PBXFileReference; lastKnownFileType = image.png; path = {q(f)}; sourceTree = \"<group>\"; }};\n")
    w(f"\t\t{ent_ref} /* entitlements.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = entitlements.plist; sourceTree = \"<group>\"; }};\n")
    w(f"\t\t{make_ref} /* Makefile */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.make; path = Makefile; sourceTree = \"<group>\"; }};\n")
    for fw in FRAMEWORKS:
        w(f"\t\t{oid('fw', fw)} /* {fw}.framework */ = {{isa = PBXFileReference; lastKnownFileType = wrapper.framework; name = {fw}.framework; path = System/Library/Frameworks/{fw}.framework; sourceTree = SDKROOT; }};\n")
    w("/* End PBXFileReference section */\n")

    w("\n/* Begin PBXFrameworksBuildPhase section */\n")
    w(f"\t\t{p_frameworks} /* Frameworks */ = {{\n\t\t\tisa = PBXFrameworksBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (\n")
    for fw in FRAMEWORKS:
        w(f"\t\t\t\t{oid('build', fw)} /* {fw}.framework in Frameworks */,\n")
    w("\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t};\n/* End PBXFrameworksBuildPhase section */\n")

    def group(gid, name, children, path=None):
        w(f"\t\t{gid} /* {name} */ = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n")
        for cid, cname in children:
            w(f"\t\t\t\t{cid} /* {cname} */,\n")
        w("\t\t\t);\n")
        w(f"\t\t\tpath = {q(path)};\n" if path else f"\t\t\tname = {q(name)};\n")
        w("\t\t\tsourceTree = \"<group>\";\n\t\t};\n")

    w("\n/* Begin PBXGroup section */\n")
    w(f"\t\t{main_group} = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n")
    for cid, cname in ((src_group, "Sources"), (res_group, "Resources"), (ent_ref, "entitlements.plist"),
                       (make_ref, "Makefile"), (fw_group, "Frameworks"), (prod_group, "Products")):
        w(f"\t\t\t\t{cid} /* {cname} */,\n")
    w("\t\t\t);\n\t\t\tsourceTree = \"<group>\";\n\t\t};\n")
    group(src_group, "Sources", [(oid("file", f), f) for f in sources], path="Sources")
    group(res_group, "Resources", [(plist_ref, "Info.plist")] + [(oid("file", "Resources", f), f) for f in resources],
          path="Resources")
    group(fw_group, "Frameworks", [(oid("fw", fw), fw + ".framework") for fw in FRAMEWORKS])
    group(prod_group, "Products", [(product, "Podfin.app")])
    w("/* End PBXGroup section */\n")

    w("\n/* Begin PBXNativeTarget section */\n")
    w(f"\t\t{target} /* Podfin */ = {{\n\t\t\tisa = PBXNativeTarget;\n")
    w(f"\t\t\tbuildConfigurationList = {tgt_cl} /* Build configuration list for PBXNativeTarget \"Podfin\" */;\n")
    w(f"\t\t\tbuildPhases = (\n\t\t\t\t{p_sources} /* Sources */,\n\t\t\t\t{p_frameworks} /* Frameworks */,\n"
      f"\t\t\t\t{p_resources} /* Resources */,\n\t\t\t\t{p_script} /* Adjust Info.plist for the Simulator */,\n\t\t\t);\n")
    w("\t\t\tbuildRules = (\n\t\t\t);\n\t\t\tdependencies = (\n\t\t\t);\n\t\t\tname = Podfin;\n\t\t\tproductName = Podfin;\n")
    w(f"\t\t\tproductReference = {product} /* Podfin.app */;\n\t\t\tproductType = \"com.apple.product-type.application\";\n\t\t}};\n")
    w("/* End PBXNativeTarget section */\n")

    w("\n/* Begin PBXProject section */\n")
    w(f"\t\t{proj} /* Project object */ = {{\n\t\t\tisa = PBXProject;\n\t\t\tattributes = {{\n\t\t\t\tLastUpgradeCheck = 0910;\n")
    w(f"\t\t\t\tTargetAttributes = {{\n\t\t\t\t\t{target} = {{\n\t\t\t\t\t\tCreatedOnToolsVersion = 9.0;\n"
      "\t\t\t\t\t\tProvisioningStyle = Automatic;\n\t\t\t\t\t};\n\t\t\t\t};\n\t\t\t};\n")
    w(f"\t\t\tbuildConfigurationList = {proj_cl} /* Build configuration list for PBXProject \"Podfin\" */;\n")
    w("\t\t\tcompatibilityVersion = \"Xcode 8.0\";\n\t\t\tdevelopmentRegion = en;\n\t\t\thasScannedForEncodings = 0;\n")
    w("\t\t\tknownRegions = (\n\t\t\t\ten,\n\t\t\t\tBase,\n\t\t\t);\n")
    w(f"\t\t\tmainGroup = {main_group};\n\t\t\tproductRefGroup = {prod_group} /* Products */;\n"
      "\t\t\tprojectDirPath = \"\";\n\t\t\tprojectRoot = \"\";\n")
    w(f"\t\t\ttargets = (\n\t\t\t\t{target} /* Podfin */,\n\t\t\t);\n\t\t}};\n/* End PBXProject section */\n")

    w("\n/* Begin PBXResourcesBuildPhase section */\n")
    w(f"\t\t{p_resources} /* Resources */ = {{\n\t\t\tisa = PBXResourcesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n"
      "\t\t\tfiles = (\n")
    for f in resources:
        w(f"\t\t\t\t{oid('build', 'res', f)} /* {f} in Resources */,\n")
    w("\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t};\n")
    w("/* End PBXResourcesBuildPhase section */\n")

    w("\n/* Begin PBXShellScriptBuildPhase section */\n")
    w(f"\t\t{p_script} /* Adjust Info.plist for the Simulator */ = {{\n\t\t\tisa = PBXShellScriptBuildPhase;\n"
      "\t\t\tbuildActionMask = 2147483647;\n")
    w("\t\t\tfiles = (\n\t\t\t);\n\t\t\tinputPaths = (\n\t\t\t);\n\t\t\tname = \"Adjust Info.plist for the Simulator\";\n"
      "\t\t\toutputPaths = (\n\t\t\t);\n")
    w(f"\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t\tshellPath = /bin/sh;\n\t\t\tshellScript = {q(PLIST_SCRIPT)};\n"
      "\t\t\tshowEnvVarsInLog = 0;\n\t\t};\n")
    w("/* End PBXShellScriptBuildPhase section */\n")

    w("\n/* Begin PBXSourcesBuildPhase section */\n")
    w(f"\t\t{p_sources} /* Sources */ = {{\n\t\t\tisa = PBXSourcesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (\n")
    for f in impl:
        w(f"\t\t\t\t{oid('build', f)} /* {f} in Sources */,\n")
    w("\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t};\n/* End PBXSourcesBuildPhase section */\n")

    common = {
        "ALWAYS_SEARCH_USER_PATHS": "NO",
        "CLANG_ENABLE_MODULES": "YES",
        "CLANG_ENABLE_OBJC_ARC": "YES",
        "GCC_C_LANGUAGE_STANDARD": "gnu99",
        "IPHONEOS_DEPLOYMENT_TARGET": "9.0",
        "SDKROOT": "iphoneos",
        "TARGETED_DEVICE_FAMILY": "1",
    }
    debug = dict(common, COPY_PHASE_STRIP="NO", DEBUG_INFORMATION_FORMAT="dwarf", ENABLE_TESTABILITY="YES",
                 GCC_OPTIMIZATION_LEVEL="0", ONLY_ACTIVE_ARCH="YES",
                 GCC_PREPROCESSOR_DEFINITIONS='(\n\t\t\t\t\t"DEBUG=1",\n\t\t\t\t\t"$(inherited)",\n\t\t\t\t)')
    release = dict(common, COPY_PHASE_STRIP="NO", DEBUG_INFORMATION_FORMAT="\"dwarf-with-dsym\"",
                   ENABLE_NS_ASSERTIONS="NO")
    tgt = {
        '"CODE_SIGN_IDENTITY[sdk=iphonesimulator*]"': '"-"',
        "CODE_SIGN_STYLE": "Automatic",
        "INFOPLIST_FILE": "Resources/Info.plist",
        "OTHER_CFLAGS": '"-Wall -Wunguarded-availability"',
        "PRODUCT_BUNDLE_IDENTIFIER": "net.jeremedia.podfin",
        "PRODUCT_NAME": "Podfin",
    }

    def config(cid, name, settings):
        w(f"\t\t{cid} /* {name} */ = {{\n\t\t\tisa = XCBuildConfiguration;\n\t\t\tbuildSettings = {{\n")
        for k in sorted(settings):
            w(f"\t\t\t\t{k} = {settings[k]};\n")
        w(f"\t\t\t}};\n\t\t\tname = {name};\n\t\t}};\n")

    w("\n/* Begin XCBuildConfiguration section */\n")
    config(proj_dbg, "Debug", debug)
    config(proj_rel, "Release", release)
    config(tgt_dbg, "Debug", tgt)
    config(tgt_rel, "Release", tgt)
    w("/* End XCBuildConfiguration section */\n")

    def clist(cid, label, d, r):
        w(f"\t\t{cid} /* Build configuration list for {label} */ = {{\n\t\t\tisa = XCConfigurationList;\n")
        w(f"\t\t\tbuildConfigurations = (\n\t\t\t\t{d} /* Debug */,\n\t\t\t\t{r} /* Release */,\n\t\t\t);\n")
        w("\t\t\tdefaultConfigurationIsVisible = 0;\n\t\t\tdefaultConfigurationName = Release;\n\t\t};\n")

    w("\n/* Begin XCConfigurationList section */\n")
    clist(proj_cl, 'PBXProject "Podfin"', proj_dbg, proj_rel)
    clist(tgt_cl, 'PBXNativeTarget "Podfin"', tgt_dbg, tgt_rel)
    w("/* End XCConfigurationList section */\n")
    w(f"\t}};\n\trootObject = {proj} /* Project object */;\n}}\n")
    return "".join(o), target


SCHEME = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "0910"
   version = "1.3">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            {ref}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         {ref}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         {ref}
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def main():
    sources = sorted(f for f in os.listdir(os.path.join(ROOT, "Sources")) if f.endswith((".m", ".h")))
    # App icons and any other images Theos would copy from Resources/.
    resources = sorted(f for f in os.listdir(os.path.join(ROOT, "Resources")) if f.endswith(".png"))
    pbxproj, target = build_pbxproj(sources, resources)
    out = os.path.join(ROOT, "Podfin.xcodeproj")
    os.makedirs(os.path.join(out, "xcshareddata", "xcschemes"), exist_ok=True)
    with open(os.path.join(out, "project.pbxproj"), "w") as fh:
        fh.write(pbxproj)
    ref = ("<BuildableReference\n"
           "               BuildableIdentifier = \"primary\"\n"
           f"               BlueprintIdentifier = \"{target}\"\n"
           "               BuildableName = \"Podfin.app\"\n"
           "               BlueprintName = \"Podfin\"\n"
           "               ReferencedContainer = \"container:Podfin.xcodeproj\">\n"
           "            </BuildableReference>")
    with open(os.path.join(out, "xcshareddata", "xcschemes", "Podfin.xcscheme"), "w") as fh:
        fh.write(SCHEME.replace("{ref}", ref))
    print(f"Wrote {out} ({sum(f.endswith('.m') for f in sources)} sources)")


if __name__ == "__main__":
    main()
