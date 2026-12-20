#!/usr/bin/env python3
"""Generate 123AV.xcodeproj/project.pbxproj from the 123AV source tree."""
from __future__ import annotations

import hashlib
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT_NAME = "123AV"
BUNDLE_ID = "com.skyfilm.av123"
DEPLOYMENT_TARGET = "16.0"
SWIFT_VERSION = "5.0"

SOURCES = {
    "App": ["AV123App.swift", "AppDelegate.swift", "Theme.swift"],
    "Models": ["Models.swift"],
    "Services": [
        "HTMLParser.swift",
        "RecClient.swift",
        "SiteClient.swift",
        "StreamResolver.swift",
        "FavoritesStore.swift",
        "ImageCache.swift",
        "PlaybackProgressStore.swift",
        "ScreenshotService.swift",
        "SubtitleService.swift",
    ],
    "Views": [
        "AgeGateView.swift",
        "MainTabView.swift",
        "HomeView.swift",
        "ListingView.swift",
        "SearchView.swift",
        "FavoritesView.swift",
        "VideoDetailView.swift",
        "CategoriesView.swift",
    ],
    "Views/Components": [
        "FeaturedCarousel.swift",
        "VideoCard.swift",
        "WebPlayerView.swift",
        "PlayerView.swift",
        "PlayerViewModel.swift",
        "PlayerControlsOverlay.swift",
        "PlayerGestureOverlay.swift",
        "PlayerPlaylistView.swift",
        "PlayerErrorView.swift",
        "KeyboardShortcutView.swift",
        "OrientationManager.swift",
    ],
}


def uid(*parts: str) -> str:
    return hashlib.md5("|".join(parts).encode("utf-8")).hexdigest()[:24].upper()


def quoted(value: str) -> str:
    if value and all(c.isalnum() or c in "._/" for c in value):
        return value
    escaped = value.replace("\\", "\\\\").replace('"', '\\"')
    return f'"{escaped}"'


def main() -> None:
    lines: list[str] = []
    add = lines.append

    build_files: list[str] = []
    file_refs: list[str] = []
    source_build_ids: list[str] = []
    resource_build_ids: list[str] = []

    def add_swift(group: str, filename: str) -> tuple[str, str]:
        path = f"{group}/{filename}"
        ref_id = uid("fileref", path)
        build_id = uid("buildfile", path)
        file_refs.append(
            f'\t\t{ref_id} /* {filename} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {quoted(filename)}; sourceTree = "<group>"; }};'
        )
        build_files.append(
            f'\t\t{build_id} /* {filename} in Sources */ = {{isa = PBXBuildFile; fileRef = {ref_id} /* {filename} */; }};'
        )
        source_build_ids.append(f'\t\t\t\t{build_id} /* {filename} in Sources */,')
        return ref_id, build_id

    group_children: dict[str, list[str]] = {}
    for group, files in SOURCES.items():
        group_children[group] = []
        for filename in files:
            ref_id, _ = add_swift(group, filename)
            group_children[group].append(f'\t\t\t\t{ref_id} /* {filename} */,')

    assets_ref = uid("fileref", "Resources/Assets.xcassets")
    assets_build = uid("buildfile", "Resources/Assets.xcassets")
    file_refs.append(
        f'\t\t{assets_ref} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; }};'
    )
    build_files.append(
        f'\t\t{assets_build} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {assets_ref} /* Assets.xcassets */; }};'
    )
    resource_build_ids.append(f'\t\t\t\t{assets_build} /* Assets.xcassets in Resources */,')

    info_ref = uid("fileref", "Info.plist")
    entitlements_ref = uid("fileref", "123AV.entitlements")
    file_refs.append(
        f'\t\t{info_ref} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};'
    )
    file_refs.append(
        f'\t\t{entitlements_ref} /* 123AV.entitlements */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.entitlements; path = 123AV.entitlements; sourceTree = "<group>"; }};'
    )

    product_ref = uid("product", PROJECT_NAME)
    file_refs.append(
        f'\t\t{product_ref} /* {PROJECT_NAME}.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = {PROJECT_NAME}.app; sourceTree = BUILT_PRODUCTS_DIR; }};'
    )

    # Group IDs
    root_group = uid("group", "root")
    app_root_group = uid("group", "123AV")
    products_group = uid("group", "Products")
    group_ids = {group: uid("group", group) for group in SOURCES}
    resources_group = uid("group", "Resources")

    # Object IDs
    project_id = uid("project", PROJECT_NAME)
    target_id = uid("target", PROJECT_NAME)
    sources_phase = uid("phase", "Sources")
    frameworks_phase = uid("phase", "Frameworks")
    resources_phase = uid("phase", "Resources")
    project_config_list = uid("configlist", "project")
    target_config_list = uid("configlist", "target")
    project_debug = uid("config", "project", "Debug")
    project_release = uid("config", "project", "Release")
    target_debug = uid("config", "target", "Debug")
    target_release = uid("config", "target", "Release")

    add("// !$*UTF8*$!")
    add("{")
    add("\tarchiveVersion = 1;")
    add("\tclasses = {")
    add("\t};")
    add("\tobjectVersion = 56;")
    add("\tobjects = {")
    add("")
    add("/* Begin PBXBuildFile section */")
    lines.extend(build_files)
    add("/* End PBXBuildFile section */")
    add("")
    add("/* Begin PBXFileReference section */")
    lines.extend(file_refs)
    add("/* End PBXFileReference section */")
    add("")
    add("/* Begin PBXFrameworksBuildPhase section */")
    add(f"\t\t{frameworks_phase} /* Frameworks */ = {{")
    add("\t\t\tisa = PBXFrameworksBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXFrameworksBuildPhase section */")
    add("")
    add("/* Begin PBXGroup section */")
    add(f"\t\t{root_group} = {{")
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add(f"\t\t\t\t{app_root_group} /* {PROJECT_NAME} */,")
    add(f"\t\t\t\t{products_group} /* Products */,")
    add("\t\t\t);")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")
    add(f"\t\t{products_group} /* Products */ = {{")
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add(f"\t\t\t\t{product_ref} /* {PROJECT_NAME}.app */,")
    add("\t\t\t);")
    add("\t\t\tname = Products;")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")
    add(f"\t\t{app_root_group} /* {PROJECT_NAME} */ = {{")
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add(f"\t\t\t\t{group_ids['App']} /* App */,")
    add(f"\t\t\t\t{group_ids['Models']} /* Models */,")
    add(f"\t\t\t\t{group_ids['Services']} /* Services */,")
    add(f"\t\t\t\t{group_ids['Views']} /* Views */,")
    add(f"\t\t\t\t{resources_group} /* Resources */,")
    add(f"\t\t\t\t{info_ref} /* Info.plist */,")
    add(f"\t\t\t\t{entitlements_ref} /* 123AV.entitlements */,")
    add("\t\t\t);")
    add(f"\t\t\tpath = {PROJECT_NAME};")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")
    for group in ["App", "Models", "Services", "Views"]:
        add(f"\t\t{group_ids[group]} /* {group} */ = {{")
        add("\t\t\tisa = PBXGroup;")
        add("\t\t\tchildren = (")
        lines.extend(group_children[group])
        if group == "Views":
            add(f"\t\t\t\t{group_ids['Views/Components']} /* Components */,")
        add("\t\t\t);")
        add(f"\t\t\tpath = {group};")
        add("\t\t\tsourceTree = \"<group>\";")
        add("\t\t};")
    add(f"\t\t{group_ids['Views/Components']} /* Components */ = {{")
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    lines.extend(group_children["Views/Components"])
    add("\t\t\t);")
    add("\t\t\tpath = Components;")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")
    add(f"\t\t{resources_group} /* Resources */ = {{")
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add(f"\t\t\t\t{assets_ref} /* Assets.xcassets */,")
    add("\t\t\t);")
    add("\t\t\tpath = Resources;")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")
    add("/* End PBXGroup section */")
    add("")
    add("/* Begin PBXNativeTarget section */")
    add(f"\t\t{target_id} /* {PROJECT_NAME} */ = {{")
    add("\t\t\tisa = PBXNativeTarget;")
    add(f"\t\t\tbuildConfigurationList = {target_config_list} /* Build configuration list for PBXNativeTarget \"{PROJECT_NAME}\" */;")
    add("\t\t\tbuildPhases = (")
    add(f"\t\t\t\t{sources_phase} /* Sources */,")
    add(f"\t\t\t\t{frameworks_phase} /* Frameworks */,")
    add(f"\t\t\t\t{resources_phase} /* Resources */,")
    add("\t\t\t);")
    add("\t\t\tbuildRules = (")
    add("\t\t\t);")
    add("\t\t\tdependencies = (")
    add("\t\t\t);")
    add(f"\t\t\tname = {PROJECT_NAME};")
    add(f"\t\t\tproductName = {PROJECT_NAME};")
    add(f"\t\t\tproductReference = {product_ref} /* {PROJECT_NAME}.app */;")
    add("\t\t\tproductType = \"com.apple.product-type.application\";")
    add("\t\t};")
    add("/* End PBXNativeTarget section */")
    add("")
    add("/* Begin PBXProject section */")
    add(f"\t\t{project_id} /* Project object */ = {{")
    add("\t\t\tisa = PBXProject;")
    add("\t\t\tattributes = {")
    add("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
    add("\t\t\t\tLastSwiftUpdateCheck = 1500;")
    add("\t\t\t\tLastUpgradeCheck = 1500;")
    add("\t\t\t\tTargetAttributes = {")
    add(f"\t\t\t\t\t{target_id} = {{")
    add("\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;")
    add("\t\t\t\t\t};")
    add("\t\t\t\t};")
    add("\t\t\t};")
    add(f"\t\t\tbuildConfigurationList = {project_config_list} /* Build configuration list for PBXProject \"{PROJECT_NAME}\" */;")
    add("\t\t\tcompatibilityVersion = \"Xcode 14.0\";")
    add("\t\t\tdevelopmentRegion = en;")
    add("\t\t\thasScannedForEncodings = 0;")
    add("\t\t\tknownRegions = (")
    add("\t\t\t\ten,")
    add("\t\t\t\tBase,")
    add("\t\t\t\t\"zh-Hans\",")
    add("\t\t\t);")
    add(f"\t\t\tmainGroup = {root_group};")
    add(f"\t\t\tproductRefGroup = {products_group} /* Products */;")
    add("\t\t\tprojectDirPath = \"\";")
    add("\t\t\tprojectRoot = \"\";")
    add("\t\t\ttargets = (")
    add(f"\t\t\t\t{target_id} /* {PROJECT_NAME} */,")
    add("\t\t\t);")
    add("\t\t};")
    add("/* End PBXProject section */")
    add("")
    add("/* Begin PBXResourcesBuildPhase section */")
    add(f"\t\t{resources_phase} /* Resources */ = {{")
    add("\t\t\tisa = PBXResourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    lines.extend(resource_build_ids)
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXResourcesBuildPhase section */")
    add("")
    add("/* Begin PBXSourcesBuildPhase section */")
    add(f"\t\t{sources_phase} /* Sources */ = {{")
    add("\t\t\tisa = PBXSourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    lines.extend(source_build_ids)
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXSourcesBuildPhase section */")
    add("")
    add("/* Begin XCBuildConfiguration section */")

    common_project = [
        "\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;",
        "\t\t\t\tCLANG_ANALYZER_NONNULL = YES;",
        "\t\t\t\tCLANG_CXX_LANGUAGE_STANDARD = \"gnu++20\";",
        "\t\t\t\tCLANG_ENABLE_MODULES = YES;",
        "\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;",
        "\t\t\t\tCLANG_ENABLE_OBJC_WEAK = YES;",
        "\t\t\t\tCOPY_PHASE_STRIP = NO;",
        "\t\t\t\tENABLE_STRICT_OBJC_MSGSEND = YES;",
        "\t\t\t\tGCC_C_LANGUAGE_STANDARD = gnu17;",
        "\t\t\t\tGCC_NO_COMMON_BLOCKS = YES;",
        f"\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = {DEPLOYMENT_TARGET};",
        "\t\t\t\tMTL_FAST_MATH = YES;",
        "\t\t\t\tSDKROOT = iphoneos;",
    ]

    def config_block(cid: str, name: str, settings: list[str]) -> None:
        add(f"\t\t{cid} /* {name} */ = {{")
        add("\t\t\tisa = XCBuildConfiguration;")
        add("\t\t\tbuildSettings = {")
        lines.extend(settings)
        add("\t\t\t};")
        add(f"\t\t\tname = {name};")
        add("\t\t};")

    project_debug_settings = common_project + [
        "\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;",
        "\t\t\t\tENABLE_TESTABILITY = YES;",
        "\t\t\t\tGCC_DYNAMIC_NO_PIC = NO;",
        "\t\t\t\tGCC_OPTIMIZATION_LEVEL = 0;",
        "\t\t\t\tGCC_PREPROCESSOR_DEFINITIONS = (",
        "\t\t\t\t\t\"DEBUG=1\",",
        "\t\t\t\t\t\"$(inherited)\",",
        "\t\t\t\t);",
        "\t\t\t\tMTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;",
        "\t\t\t\tONLY_ACTIVE_ARCH = YES;",
        "\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;",
        "\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-Onone\";",
    ]
    project_release_settings = common_project + [
        "\t\t\t\tDEBUG_INFORMATION_FORMAT = \"dwarf-with-dsym\";",
        "\t\t\t\tENABLE_NS_ASSERTIONS = NO;",
        "\t\t\t\tMTL_ENABLE_DEBUG_INFO = NO;",
        "\t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;",
        "\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-O\";",
        "\t\t\t\tVALIDATE_PRODUCT = YES;",
    ]
    target_common = [
        "\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;",
        "\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;",
        f"\t\t\t\tCODE_SIGN_ENTITLEMENTS = {PROJECT_NAME}/{PROJECT_NAME}.entitlements;",
        "\t\t\t\tCODE_SIGN_STYLE = Automatic;",
        "\t\t\t\tCURRENT_PROJECT_VERSION = 1;",
        "\t\t\t\tDEVELOPMENT_TEAM = \"\";",
        "\t\t\t\tGENERATE_INFOPLIST_FILE = NO;",
        f"\t\t\t\tINFOPLIST_FILE = {PROJECT_NAME}/Info.plist;",
        f"\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = {DEPLOYMENT_TARGET};",
        "\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (",
        "\t\t\t\t\t\"$(inherited)\",",
        "\t\t\t\t\t\"@executable_path/Frameworks\",",
        "\t\t\t\t);",
        "\t\t\t\tMARKETING_VERSION = 1.0;",
        f"\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = {BUNDLE_ID};",
        "\t\t\t\tPRODUCT_NAME = \"$(TARGET_NAME)\";",
        "\t\t\t\tSUPPORTS_MACCATALYST = NO;",
        "\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;",
        f"\t\t\t\tSWIFT_VERSION = {SWIFT_VERSION};",
        "\t\t\t\tTARGETED_DEVICE_FAMILY = 1;",
    ]
    config_block(project_debug, "Debug", project_debug_settings)
    config_block(project_release, "Release", project_release_settings)
    config_block(target_debug, "Debug", target_common)
    config_block(target_release, "Release", target_common)
    add("/* End XCBuildConfiguration section */")
    add("")
    add("/* Begin XCConfigurationList section */")
    add(f"\t\t{project_config_list} /* Build configuration list for PBXProject \"{PROJECT_NAME}\" */ = {{")
    add("\t\t\tisa = XCConfigurationList;")
    add("\t\t\tbuildConfigurations = (")
    add(f"\t\t\t\t{project_debug} /* Debug */,")
    add(f"\t\t\t\t{project_release} /* Release */,")
    add("\t\t\t);")
    add("\t\t\tdefaultConfigurationIsVisible = 0;")
    add("\t\t\tdefaultConfigurationName = Release;")
    add("\t\t};")
    add(f"\t\t{target_config_list} /* Build configuration list for PBXNativeTarget \"{PROJECT_NAME}\" */ = {{")
    add("\t\t\tisa = XCConfigurationList;")
    add("\t\t\tbuildConfigurations = (")
    add(f"\t\t\t\t{target_debug} /* Debug */,")
    add(f"\t\t\t\t{target_release} /* Release */,")
    add("\t\t\t);")
    add("\t\t\tdefaultConfigurationIsVisible = 0;")
    add("\t\t\tdefaultConfigurationName = Release;")
    add("\t\t};")
    add("/* End XCConfigurationList section */")
    add("\t};")
    add(f"\trootObject = {project_id} /* Project object */;")
    add("}")

    project_dir = ROOT / f"{PROJECT_NAME}.xcodeproj"
    project_dir.mkdir(exist_ok=True)
    (project_dir / "project.pbxproj").write_text("\n".join(lines) + "\n", encoding="utf-8")

    scheme_dir = project_dir / "xcshareddata" / "xcschemes"
    scheme_dir.mkdir(parents=True, exist_ok=True)
    buildable = (
        f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target_id}" '
        f'BuildableName="{PROJECT_NAME}.app" BlueprintName="{PROJECT_NAME}" '
        f'ReferencedContainer="container:{PROJECT_NAME}.xcodeproj"></BuildableReference>'
    )
    scheme = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1500" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
            {buildable}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
   </TestAction>
   <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         {buildable}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         {buildable}
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration="Debug"></AnalyzeAction>
   <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"></ArchiveAction>
</Scheme>
'''
    (scheme_dir / f"{PROJECT_NAME}.xcscheme").write_text(scheme, encoding="utf-8")
    print(f"Wrote {project_dir / 'project.pbxproj'} ({len(lines)} lines)")
    print(f"Wrote {scheme_dir / (PROJECT_NAME + '.xcscheme')}")


if __name__ == "__main__":
    main()
