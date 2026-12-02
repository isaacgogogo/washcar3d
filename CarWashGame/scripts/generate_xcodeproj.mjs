import fs from "node:fs";
import path from "node:path";

const ROOT = "/Volumes/硬盘盒/WorkSpace/洗車/CarWashGame";
const PROJ_DIR = path.join(ROOT, "CarWashGame.xcodeproj");
const SCHEME_DIR = path.join(PROJ_DIR, "xcshareddata", "xcschemes");

fs.mkdirSync(SCHEME_DIR, { recursive: true });

let idCounter = 1;
function nextId(prefix = "A1") {
  const num = (idCounter++).toString(16).toUpperCase().padStart(20, "0");
  return `${prefix}00${num}`;
}

const appSwiftFiles = [
  "CarWashGame/App/CarWashGameApp.swift",
  "CarWashGame/Models/District.swift",
  "CarWashGame/Models/GamePersistence.swift",
  "CarWashGame/Models/Localization.swift",
  "CarWashGame/Models/ShopEconomy.swift",
  "CarWashGame/Models/VehicleCatalog.swift",
  "CarWashGame/Models/WashStage.swift",
  "CarWashGame/Engine/ASMRSoundEngine.swift",
  "CarWashGame/Engine/CarMotion.swift",
  "CarWashGame/Engine/GarageEnvironment.swift",
  "CarWashGame/Engine/StreetScene.swift",
  "CarWashGame/Engine/ThumbnailStudio.swift",
  "CarWashGame/Engine/ToolRig.swift",
  "CarWashGame/Engine/WashMaskBuffer.swift",
  "CarWashGame/Engine/WashSceneController.swift",
  "CarWashGame/Engine/WashShader.swift",
  "CarWashGame/ViewModels/GameViewModel.swift",
  "CarWashGame/Views/CustomerBannerView.swift",
  "CarWashGame/Views/DistrictMapView.swift",
  "CarWashGame/Views/GameTheme.swift",
  "CarWashGame/Views/GarageShopSheet.swift",
  "CarWashGame/Views/MainGameView.swift",
  "CarWashGame/Views/ShopfrontKit.swift",
  "CarWashGame/Views/StageClearOverlay.swift",
  "CarWashGame/Views/StorefrontVisualView.swift",
  "CarWashGame/Views/StreetHUDView.swift",
  "CarWashGame/Views/ToolDockView.swift",
  "CarWashGame/Views/VehicleAlbumView.swift",
];

const testSwiftFiles = [
  "CarWashGameTests/CarWashGameTests.swift",
];

const fileRefs = [];
const buildFiles = [];
const appSourcesPhase = [];
const appResourcesPhase = [];
const testSourcesPhase = [];

const groups = {};
function ensureGroupKey(groupName) {
  if (!groups[groupName]) {
    groups[groupName] = { id: nextId("G1"), name: groupName, children: [] };
  }
  return groups[groupName];
}

// Create file refs for Swift sources
function addSwiftFile(relPath, target) {
  const fileId = nextId("F1");
  const buildId = nextId("B1");
  const baseName = path.basename(relPath);
  const dirParts = relPath.split("/");
  const subGroup = dirParts.slice(0, -1).join("/");

  fileRefs.push(
    `\t\t${fileId} /* ${baseName} */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "${baseName}"; sourceTree = "<group>"; };`
  );
  buildFiles.push(
    `\t\t${buildId} /* ${baseName} in Sources */ = {isa = PBXBuildFile; fileRef = ${fileId} /* ${baseName} */; };`
  );
  ensureGroupKey(subGroup).children.push(`${fileId} /* ${baseName} */`);

  if (target === "app") {
    appSourcesPhase.push(`${buildId} /* ${baseName} in Sources */`);
  } else {
    testSourcesPhase.push(`${buildId} /* ${baseName} in Sources */`);
  }
  return fileId;
}

for (const f of appSwiftFiles) addSwiftFile(f, "app");
for (const f of testSwiftFiles) addSwiftFile(f, "test");

// Info.plist (not in resources build phase, referenced in build settings)
const infoPlistId = nextId("F2");
fileRefs.push(
  `\t\t${infoPlistId} /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; };`
);
ensureGroupKey("CarWashGame/App").children.push(`${infoPlistId} /* Info.plist */`);

// Assets.xcassets
const assetsId = nextId("F2");
const assetsBuildId = nextId("B2");
fileRefs.push(
  `\t\t${assetsId} /* Assets.xcassets */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; };`
);
buildFiles.push(
  `\t\t${assetsBuildId} /* Assets.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = ${assetsId} /* Assets.xcassets */; };`
);
ensureGroupKey("CarWashGame/Resources").children.push(`${assetsId} /* Assets.xcassets */`);
appResourcesPhase.push(`${assetsBuildId} /* Assets.xcassets in Resources */`);

// LaunchScreen.storyboard
const launchSbId = nextId("F2");
const launchSbBuildId = nextId("B2");
fileRefs.push(
  `\t\t${launchSbId} /* LaunchScreen.storyboard */ = {isa = PBXFileReference; lastKnownFileType = file.storyboard; path = LaunchScreen.storyboard; sourceTree = "<group>"; };`
);
buildFiles.push(
  `\t\t${launchSbBuildId} /* LaunchScreen.storyboard in Resources */ = {isa = PBXBuildFile; fileRef = ${launchSbId} /* LaunchScreen.storyboard */; };`
);
ensureGroupKey("CarWashGame/Resources").children.push(`${launchSbId} /* LaunchScreen.storyboard */`);
appResourcesPhase.push(`${launchSbBuildId} /* LaunchScreen.storyboard in Resources */`);

// Models folder reference (blue folder -> copies Models/*.usdz cleanly)
const modelsFolderId = nextId("F2");
const modelsFolderBuildId = nextId("B2");
fileRefs.push(
  `\t\t${modelsFolderId} /* Models */ = {isa = PBXFileReference; lastKnownFileType = folder; path = Models; sourceTree = "<group>"; };`
);
buildFiles.push(
  `\t\t${modelsFolderBuildId} /* Models in Resources */ = {isa = PBXBuildFile; fileRef = ${modelsFolderId} /* Models */; };`
);
ensureGroupKey("CarWashGame/Resources").children.push(`${modelsFolderId} /* Models */`);
appResourcesPhase.push(`${modelsFolderBuildId} /* Models in Resources */`);

// Sounds folder reference (blue folder -> copies Sounds/*.wav cleanly)
const soundsFolderId = nextId("F2");
const soundsFolderBuildId = nextId("B2");
fileRefs.push(
  `\t\t${soundsFolderId} /* Sounds */ = {isa = PBXFileReference; lastKnownFileType = folder; path = Sounds; sourceTree = "<group>"; };`
);
buildFiles.push(
  `\t\t${soundsFolderBuildId} /* Sounds in Resources */ = {isa = PBXBuildFile; fileRef = ${soundsFolderId} /* Sounds */; };`
);
ensureGroupKey("CarWashGame/Resources").children.push(`${soundsFolderId} /* Sounds */`);
appResourcesPhase.push(`${soundsFolderBuildId} /* Sounds in Resources */`);

// Localized InfoPlist.strings VariantGroup (Japanese only)
const lprojLangs = ["ja"];
const variantChildren = [];
for (const lang of lprojLangs) {
  const fId = nextId("F3");
  fileRefs.push(
    `\t\t${fId} /* ${lang} */ = {isa = PBXFileReference; lastKnownFileType = text.plist.strings; name = "${lang}"; path = "${lang}.lproj/InfoPlist.strings"; sourceTree = "<group>"; };`
  );
  variantChildren.push(`${fId} /* ${lang} */`);
}
const variantGroupId = nextId("V1");
const variantBuildId = nextId("B3");
buildFiles.push(
  `\t\t${variantBuildId} /* InfoPlist.strings in Resources */ = {isa = PBXBuildFile; fileRef = ${variantGroupId} /* InfoPlist.strings */; };`
);
ensureGroupKey("CarWashGame/Resources").children.push(`${variantGroupId} /* InfoPlist.strings */`);
appResourcesPhase.push(`${variantBuildId} /* InfoPlist.strings in Resources */`);

// Products
const appProductId = nextId("P1");
const testProductId = nextId("P1");
fileRefs.push(
  `\t\t${appProductId} /* CarWashGame.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = CarWashGame.app; sourceTree = BUILT_PRODUCTS_DIR; };`
);
fileRefs.push(
  `\t\t${testProductId} /* CarWashGameTests.xctest */ = {isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = CarWashGameTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };`
);

// Groups hierarchy
const rootGroupId = nextId("G0");
const productsGroupId = nextId("G0");
const appRootGroupId = nextId("G0");
const testsRootGroupId = nextId("G0");

const groupEntries = [
  `\t\t${rootGroupId} = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t${appRootGroupId} /* CarWashGame */,
\t\t\t\t${testsRootGroupId} /* CarWashGameTests */,
\t\t\t\t${productsGroupId} /* Products */,
\t\t\t);
\t\t\tsourceTree = "<group>";
\t\t};`,
  `\t\t${productsGroupId} /* Products */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t${appProductId} /* CarWashGame.app */,
\t\t\t\t${testProductId} /* CarWashGameTests.xctest */,
\t\t\t);
\t\t\tname = Products;
\t\t\tsourceTree = "<group>";
\t\t};`,
  `\t\t${appRootGroupId} /* CarWashGame */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t${groups["CarWashGame/App"].id} /* App */,
\t\t\t\t${groups["CarWashGame/Models"].id} /* Models */,
\t\t\t\t${groups["CarWashGame/Engine"].id} /* Engine */,
\t\t\t\t${groups["CarWashGame/ViewModels"].id} /* ViewModels */,
\t\t\t\t${groups["CarWashGame/Views"].id} /* Views */,
\t\t\t\t${groups["CarWashGame/Resources"].id} /* Resources */,
\t\t\t);
\t\t\tpath = CarWashGame;
\t\t\tsourceTree = "<group>";
\t\t};`,
  `\t\t${testsRootGroupId} /* CarWashGameTests */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
${groups["CarWashGameTests"].children.map((c) => `\t\t\t\t${c},`).join("\n")}
\t\t\t);
\t\t\tpath = CarWashGameTests;
\t\t\tsourceTree = "<group>";
\t\t};`,
];

for (const key of ["CarWashGame/App", "CarWashGame/Models", "CarWashGame/Engine", "CarWashGame/ViewModels", "CarWashGame/Views", "CarWashGame/Resources"]) {
  const g = groups[key];
  const folderName = path.basename(key);
  groupEntries.push(
    `\t\t${g.id} /* ${folderName} */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
${g.children.map((c) => `\t\t\t\t${c},`).join("\n")}
\t\t\t);
\t\t\tpath = ${folderName};
\t\t\tsourceTree = "<group>";
\t\t};`
  );
}

// Target & Project IDs
const projectId = nextId("PR");
const appTargetId = nextId("T1");
const testTargetId = nextId("T2");
const appSourcesPhaseId = nextId("S1");
const appFrameworksPhaseId = nextId("FR1");
const appResourcesPhaseId = nextId("R1");
const testSourcesPhaseId = nextId("S2");
const testFrameworksPhaseId = nextId("FR2");
const testResourcesPhaseId = nextId("R2");
const targetProxyId = nextId("PX");
const targetDependencyId = nextId("TD");

const projDebugCfg = nextId("C0");
const projReleaseCfg = nextId("C0");
const projCfgListId = nextId("CL");
const appDebugCfg = nextId("C1");
const appReleaseCfg = nextId("C1");
const appCfgListId = nextId("CL");
const testDebugCfg = nextId("C2");
const testReleaseCfg = nextId("C2");
const testCfgListId = nextId("CL");

const pbxproj = `// !$*UTF8*$!
{
\tarchiveVersion = 1;
\tclasses = {
\t};
\tobjectVersion = 56;
\tobjects = {

/* Begin PBXBuildFile section */
${buildFiles.join("\n")}
/* End PBXBuildFile section */

/* Begin PBXContainerItemProxy section */
\t\t${targetProxyId} /* PBXContainerItemProxy */ = {
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = ${projectId} /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = ${appTargetId};
\t\t\tremoteInfo = CarWashGame;
\t\t};
/* End PBXContainerItemProxy section */

/* Begin PBXFileReference section */
${fileRefs.join("\n")}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
\t\t${appFrameworksPhaseId} /* Frameworks */ = {
\t\t\tisa = PBXFrameworksBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
\t\t${testFrameworksPhaseId} /* Frameworks */ = {
\t\t\tisa = PBXFrameworksBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
${groupEntries.join("\n")}
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
\t\t${appTargetId} /* CarWashGame */ = {
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = ${appCfgListId} /* Build configuration list for PBXNativeTarget "CarWashGame" */;
\t\t\tbuildPhases = (
\t\t\t\t${appSourcesPhaseId} /* Sources */,
\t\t\t\t${appFrameworksPhaseId} /* Frameworks */,
\t\t\t\t${appResourcesPhaseId} /* Resources */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
\t\t\tname = CarWashGame;
\t\t\tproductName = CarWashGame;
\t\t\tproductReference = ${appProductId} /* CarWashGame.app */;
\t\t\tproductType = "com.apple.product-type.application";
\t\t};
\t\t${testTargetId} /* CarWashGameTests */ = {
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = ${testCfgListId} /* Build configuration list for PBXNativeTarget "CarWashGameTests" */;
\t\t\tbuildPhases = (
\t\t\t\t${testSourcesPhaseId} /* Sources */,
\t\t\t\t${testFrameworksPhaseId} /* Frameworks */,
\t\t\t\t${testResourcesPhaseId} /* Resources */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t\t${targetDependencyId} /* PBXTargetDependency */,
\t\t\t);
\t\t\tname = CarWashGameTests;
\t\t\tproductName = CarWashGameTests;
\t\t\tproductReference = ${testProductId} /* CarWashGameTests.xctest */;
\t\t\tproductType = "com.apple.product-type.bundle.unit-test";
\t\t};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
\t\t${projectId} /* Project object */ = {
\t\t\tisa = PBXProject;
\t\t\tattributes = {
\t\t\t\tBuildIndependentTargetsInParallel = 1;
\t\t\t\tLastSwiftUpdateCheck = 1540;
\t\t\t\tLastUpgradeCheck = 1540;
\t\t\t\tTargetAttributes = {
\t\t\t\t\t${appTargetId} = {
\t\t\t\t\t\tCreatedOnToolsVersion = 15.4;
\t\t\t\t\t};
\t\t\t\t\t${testTargetId} = {
\t\t\t\t\t\tCreatedOnToolsVersion = 15.4;
\t\t\t\t\t\tTestTargetID = ${appTargetId};
\t\t\t\t\t};
\t\t\t\t};
\t\t\t};
\t\t\tbuildConfigurationList = ${projCfgListId} /* Build configuration list for PBXProject "CarWashGame" */;
\t\t\tcompatibilityVersion = "Xcode 14.0";
\t\t\tdevelopmentRegion = ja;
\t\t\thasScannedForEncodings = 0;
\t\t\tknownRegions = (
\t\t\t\tja,
\t\t\t\tBase,
\t\t\t);
\t\t\tmainGroup = ${rootGroupId};
\t\t\tproductRefGroup = ${productsGroupId} /* Products */;
\t\t\tprojectDirPath = "";
\t\t\tprojectRoot = "";
\t\t\ttargets = (
\t\t\t\t${appTargetId} /* CarWashGame */,
\t\t\t\t${testTargetId} /* CarWashGameTests */,
\t\t\t);
\t\t};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
\t\t${appResourcesPhaseId} /* Resources */ = {
\t\t\tisa = PBXResourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
${appResourcesPhase.map((f) => `\t\t\t\t${f},`).join("\n")}
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
\t\t${testResourcesPhaseId} /* Resources */ = {
\t\t\tisa = PBXResourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
\t\t${appSourcesPhaseId} /* Sources */ = {
\t\t\tisa = PBXSourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
${appSourcesPhase.map((f) => `\t\t\t\t${f},`).join("\n")}
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
\t\t${testSourcesPhaseId} /* Sources */ = {
\t\t\tisa = PBXSourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
${testSourcesPhase.map((f) => `\t\t\t\t${f},`).join("\n")}
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
/* End PBXSourcesBuildPhase section */

/* Begin PBXTargetDependency section */
\t\t${targetDependencyId} /* PBXTargetDependency */ = {
\t\t\tisa = PBXTargetDependency;
\t\t\ttarget = ${appTargetId} /* CarWashGame */;
\t\t\ttargetProxy = ${targetProxyId} /* PBXContainerItemProxy */;
\t\t};
/* End PBXTargetDependency section */

/* Begin PBXVariantGroup section */
\t\t${variantGroupId} /* InfoPlist.strings */ = {
\t\t\tisa = PBXVariantGroup;
\t\t\tchildren = (
${variantChildren.map((c) => `\t\t\t\t${c},`).join("\n")}
\t\t\t);
\t\t\tname = InfoPlist.strings;
\t\t\tsourceTree = "<group>";
\t\t};
/* End PBXVariantGroup section */

/* Begin XCBuildConfiguration section */
\t\t${projDebugCfg} /* Debug */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {
\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
\t\t\t\tCLANG_ENABLE_MODULES = YES;
\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;
\t\t\t\tCOPY_PHASE_STRIP = NO;
\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;
\t\t\t\tENABLE_TESTABILITY = YES;
\t\t\t\tGCC_OPTIMIZATION_LEVEL = 0;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;
\t\t\t\tMTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
\t\t\t\tONLY_ACTIVE_ARCH = YES;
\t\t\t\tSDKROOT = iphoneos;
\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t};
\t\t\tname = Debug;
\t\t};
\t\t${projReleaseCfg} /* Release */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {
\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
\t\t\t\tCLANG_ENABLE_MODULES = YES;
\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;
\t\t\t\tCOPY_PHASE_STRIP = NO;
\t\t\t\tDEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
\t\t\t\tENABLE_NS_ASSERTIONS = NO;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;
\t\t\t\tMTL_ENABLE_DEBUG_INFO = NO;
\t\t\t\tSDKROOT = iphoneos;
\t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;
\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-O";
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tVALIDATE_PRODUCT = YES;
\t\t\t};
\t\t\tname = Release;
\t\t};
\t\t${appDebugCfg} /* Debug */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {
\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tENABLE_PREVIEWS = YES;
\t\t\t\tGENERATE_INFOPLIST_FILE = NO;
\t\t\t\tINFOPLIST_FILE = CarWashGame/App/Info.plist;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"@executable_path/Frameworks",
\t\t\t\t);
\t\t\t\tMARKETING_VERSION = 1.0;
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.pikawash.carwash3d;
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
\t\t\t\tSUPPORTS_MACCATALYST = NO;
\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t};
\t\t\tname = Debug;
\t\t};
\t\t${appReleaseCfg} /* Release */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {
\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tENABLE_PREVIEWS = YES;
\t\t\t\tGENERATE_INFOPLIST_FILE = NO;
\t\t\t\tINFOPLIST_FILE = CarWashGame/App/Info.plist;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"@executable_path/Frameworks",
\t\t\t\t);
\t\t\t\tMARKETING_VERSION = 1.0;
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.pikawash.carwash3d;
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
\t\t\t\tSUPPORTS_MACCATALYST = NO;
\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t};
\t\t\tname = Release;
\t\t};
\t\t${testDebugCfg} /* Debug */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {
\t\t\t\tBUNDLE_LOADER = "$(TEST_HOST)";
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tGENERATE_INFOPLIST_FILE = YES;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;
\t\t\t\tMARKETING_VERSION = 1.0;
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.pikawash.carwash3d.tests;
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
\t\t\t\tSWIFT_EMIT_LOC_STRINGS = NO;
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t\tTEST_HOST = "$(BUILT_PRODUCTS_DIR)/CarWashGame.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/CarWashGame";
\t\t\t};
\t\t\tname = Debug;
\t\t};
\t\t${testReleaseCfg} /* Release */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {
\t\t\t\tBUNDLE_LOADER = "$(TEST_HOST)";
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tGENERATE_INFOPLIST_FILE = YES;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;
\t\t\t\tMARKETING_VERSION = 1.0;
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.pikawash.carwash3d.tests;
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
\t\t\t\tSWIFT_EMIT_LOC_STRINGS = NO;
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t\tTEST_HOST = "$(BUILT_PRODUCTS_DIR)/CarWashGame.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/CarWashGame";
\t\t\t};
\t\t\tname = Release;
\t\t};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
\t\t${projCfgListId} /* Build configuration list for PBXProject "CarWashGame" */ = {
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t${projDebugCfg} /* Debug */,
\t\t\t\t${projReleaseCfg} /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t};
\t\t${appCfgListId} /* Build configuration list for PBXNativeTarget "CarWashGame" */ = {
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t${appDebugCfg} /* Debug */,
\t\t\t\t${appReleaseCfg} /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t};
\t\t${testCfgListId} /* Build configuration list for PBXNativeTarget "CarWashGameTests" */ = {
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t${testDebugCfg} /* Debug */,
\t\t\t\t${testReleaseCfg} /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t};
/* End XCConfigurationList section */
\t};
\trootObject = ${projectId} /* Project object */;
}
`;

const xcscheme = `<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1540"
   version = "1.7">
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
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "${appTargetId}"
               BuildableName = "CarWashGame.app"
               BlueprintName = "CarWashGame"
               ReferencedContainer = "container:CarWashGame.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
      <Testables>
         <TestableReference
            skipped = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "${testTargetId}"
               BuildableName = "CarWashGameTests.xctest"
               BlueprintName = "CarWashGameTests"
               ReferencedContainer = "container:CarWashGame.xcodeproj">
            </BuildableReference>
         </TestableReference>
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
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "${appTargetId}"
            BuildableName = "CarWashGame.app"
            BlueprintName = "CarWashGame"
            ReferencedContainer = "container:CarWashGame.xcodeproj">
         </BuildableReference>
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
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "${appTargetId}"
            BuildableName = "CarWashGame.app"
            BlueprintName = "CarWashGame"
            ReferencedContainer = "container:CarWashGame.xcodeproj">
         </BuildableReference>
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
`;

fs.writeFileSync(path.join(PROJ_DIR, "project.pbxproj"), pbxproj, "utf8");
fs.writeFileSync(path.join(SCHEME_DIR, "CarWashGame.xcscheme"), xcscheme, "utf8");
console.log("Generated CarWashGame.xcodeproj successfully.");
