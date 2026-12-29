import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct S004PermissionGuideView: View {
    @EnvironmentObject private var state: HostAppState

    @State private var hasMotekeyEnabled = false
    @State private var hasManuallyConfirmedKeyboardSetup = false
    @State private var showError = false
    @State private var hasReturnedFromSettings = false
    @State private var didOpenSystemSettings = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Spacer()
                    Image(systemName: "keyboard.badge.ellipsis")
                        .font(.system(size: 48))
                        .foregroundStyle(.pink)
                    Spacer()
                }

                Text(HostCopy.S004.prepHeadline)
                    .font(.headline)

                Text(HostCopy.S004.prepSubheadline)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 8) {
                    Text(HostCopy.S004.sectionKeyboard)
                        .font(.subheadline.bold())
                    Text(HostCopy.S004.keyboardStep1)
                    Text(HostCopy.S004.keyboardStep2)
                    Text(HostCopy.S004.keyboardStep3)
                    Text(HostCopy.S004.keyboardStep4)
                    Text(HostCopy.S004.keyboardStep5)
                }
                .foregroundStyle(.secondary)

                Button(HostCopy.S004.openSettings) {
                    openSettings()
                }
                .buttonStyle(.bordered)

                Toggle(
                    HostCopy.S004.keyboardManualConfirmation,
                    isOn: $hasManuallyConfirmedKeyboardSetup
                )

                if !hasMotekeyEnabled {
                    Text(HostCopy.S004.keyboardDetectionFailedHint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Button(HostCopy.S004.next) {
                    state.updateFullAccessGranted(true)
                    state.navigationPath.append(HostRoute.keyboardComplete)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!(hasMotekeyEnabled || hasManuallyConfirmedKeyboardSetup))

                if showError {
                    Text(HostCopy.S004.permissionError)
                        .font(.caption)
                        .foregroundStyle(.red)

                    Button(HostCopy.S004.reopenSettings) {
                        openSettings()
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
        }
        .navigationTitle(HostCopy.S004.preparationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            checkKeyboardPermission(updateErrorState: false)
        }
#if canImport(UIKit)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            let shouldUpdateError = didOpenSystemSettings
            hasReturnedFromSettings = hasReturnedFromSettings || shouldUpdateError
            checkKeyboardPermission(updateErrorState: shouldUpdateError)
            didOpenSystemSettings = false
        }
#endif
    }

    private func checkKeyboardPermission(updateErrorState: Bool) {
#if canImport(UIKit)
        hasMotekeyEnabled = state.isMotekeyEnabled(activeInputModes: UITextInputMode.activeInputModes)
        state.updateFullAccessGranted(hasMotekeyEnabled)
        showError = state.shouldShowKeyboardPermissionError(
            updateErrorState: updateErrorState,
            hasReturnedFromSettings: hasReturnedFromSettings,
            isMotekeyEnabled: hasMotekeyEnabled
        )
#else
        hasMotekeyEnabled = false
        state.updateFullAccessGranted(false)
        showError = updateErrorState
#endif
    }

    private func openSettings() {
#if canImport(UIKit)
        didOpenSystemSettings = true
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsURL)
#endif
    }

}

struct S004CompleteView: View {
    @EnvironmentObject private var state: HostAppState

    var body: some View {
        VStack(spacing: 16) {
            CheckmarkAnimationView()
            Text(HostCopy.S004.completeHeadline)
                .font(.title3)
            Text(HostCopy.S004.completeSubheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Button(HostCopy.S004.viewTutorial) {
                HostHaptics.success()
                state.navigationPath.append(HostRoute.tutorial)
            }
            .buttonStyle(.borderedProminent)

            Button(HostCopy.S004.later) {
                state.completeSetupAndReturnHome()
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .navigationTitle(HostCopy.S004.completeTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct S004TutorialView: View {
    @EnvironmentObject private var state: HostAppState

    var body: some View {
        VStack {
            List {
                ForEach(Array(HostCopy.S004.tutorialSteps.enumerated()), id: \.offset) { index, step in
                    Label { Text(step) } icon: { Text("\(index + 1)").bold().foregroundStyle(.pink) }
                }
            }

            Button(HostCopy.S004.start) {
                HostHaptics.success()
                state.completeSetupAndReturnHome()
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .navigationTitle(HostCopy.S004.tutorialTitle)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(HostCopy.S004.close) {
                    HostHaptics.success()
                    state.completeSetupAndReturnHome()
                }
            }
        }
    }
}
