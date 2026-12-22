SWIFTC ?= xcrun swiftc
PYTHON ?= python3
SIGN_IDENTITY ?= -
BUNDLE_ID = org.approvalbridge.desktop
APP = build/Approval Bridge.app
FLAGS = -swift-version 5 -O -framework Cocoa -framework ApplicationServices -framework ServiceManagement -framework Security
CORE = Sources/ApprovalBridge/BridgeRunMode.swift Sources/ApprovalBridge/ApprovalCore.swift Sources/ApprovalBridge/ApprovalText.swift Sources/ApprovalBridge/ApprovalHistory.swift Sources/ApprovalBridge/CursorCompatibility.swift Sources/ApprovalBridge/CurrentApprovalProfile.swift Sources/ApprovalBridge/CardProfiles.swift Sources/ApprovalBridge/ShellRowProfile.swift Sources/ApprovalBridge/FileApprovalProfile.swift Sources/ApprovalBridge/CompactFileHeader.swift Sources/ApprovalBridge/MCPApprovalProfile.swift Sources/ApprovalBridge/FlattenedMCPProfile.swift Sources/ApprovalBridge/NativeSummaryProfile.swift Sources/ApprovalBridge/NativeFileProfile.swift Sources/ApprovalBridge/AgentTrayProfile.swift Sources/ApprovalBridge/AgentQuestionProfile.swift Sources/ApprovalBridge/BackgroundApproval.swift Sources/ApprovalBridge/ApprovalRelay.swift Sources/ApprovalBridge/IslandClient.swift Sources/ApprovalBridge/RuntimeSettings.swift Sources/ApprovalBridge/Environment.swift Sources/ApprovalBridge/AXChildReader.swift Sources/ApprovalBridge/AXAccess.swift Sources/ApprovalBridge/ScanEvidence.swift Sources/ApprovalBridge/AccessibilityScanner.swift Sources/ApprovalBridge/NativeDecisionGate.swift
SOURCES = $(CORE) Sources/ApprovalBridge/App.swift
TESTS = Tests/Tests.swift Tests/RuntimeTests.swift Tests/TransportTests.swift Tests/RelayTests.swift Tests/CardProfileTests.swift Tests/AXChildReaderTests.swift Tests/FileApprovalTests.swift Tests/CompactFileTests.swift Tests/ScannerIntegrationTests.swift Tests/ScanRoundtripTests.swift Tests/ScanEvidenceTests.swift Tests/DiagnosticModeTests.swift Tests/MCPProfileTests.swift Tests/MCPProbeClient.swift Tests/SelfReferenceTests.swift Tests/ShellRowTests.swift Tests/FlattenedMCPTests.swift Tests/NativeSummaryTests.swift Tests/NativeFileTests.swift Tests/LocalizedApprovalTests.swift Tests/CurrentCompatibilityTests.swift Tests/CurrentShellLiveTests.swift Tests/AgentTrayTests.swift Tests/AgentsSummaryTests.swift Tests/AgentsMCPTests.swift Tests/ApprovalHistoryTests.swift Tests/AgentQuestionTests.swift Tests/BackgroundApprovalTests.swift

.PHONY: all build test check-cli package
all: build

build: build/ApprovalBridge Resources/Info.plist
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	@{ shasum -a 256 build/ApprovalBridge Resources/Info.plist; printf '%s\n' "$(SIGN_IDENTITY)"; } > build/inputs.sha256
	@if ! cmp -s build/inputs.sha256 "$(APP)/Contents/Resources/inputs.sha256" || ! codesign --verify --strict "$(APP)" 2>/dev/null; then \
		cp build/ApprovalBridge "$(APP)/Contents/MacOS/ApprovalBridge" && \
		cp Resources/Info.plist "$(APP)/Contents/Info.plist" && \
		cp build/inputs.sha256 "$(APP)/Contents/Resources/inputs.sha256" && \
		codesign --force --options runtime --timestamp=none --sign "$(SIGN_IDENTITY)" --identifier "$(BUNDLE_ID)" "$(APP)"; \
	else printf 'Unchanged application: retaining signature.\n'; fi

build/ApprovalBridge: $(SOURCES)
	mkdir -p build
	$(SWIFTC) $(FLAGS) $(SOURCES) -o $@

build/bridge-tests: $(CORE) $(TESTS)
	mkdir -p build
	$(SWIFTC) $(FLAGS) $(CORE) $(TESTS) -o $@

test: build/bridge-tests
	./build/bridge-tests
	PYTHONDONTWRITEBYTECODE=1 $(PYTHON) -B -m unittest discover -s Tests -p 'test_*.py' -v

check-cli:
	PYTHONDONTWRITEBYTECODE=1 $(PYTHON) -B cli/approval_bridge.py --help

package:
	PYTHONDONTWRITEBYTECODE=1 $(PYTHON) -B tools/source_package.py
