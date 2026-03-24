//
//  MenuBarPopoverView.swift
//  ClaudeMeter
//
//  Created by Edd on 2026-01-14.
//

import SwiftUI

/// Root view for the menu bar popover, switching between setup and usage.
/// Shows a segmented account picker when both accounts are enabled.
struct MenuBarPopoverView: View {
    @Bindable var appModel: AppModel
    let onRequestClose: () -> Void

    private var bothAccountsEnabled: Bool {
        appModel.accounts[0].config.isEnabled && appModel.accounts[1].config.isEnabled
    }

    var body: some View {
        VStack(spacing: 0) {
            if bothAccountsEnabled {
                Picker("", selection: $appModel.selectedAccountIndex) {
                    Text(appModel.accounts[0].config.label).tag(0)
                    Text(appModel.accounts[1].config.label).tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, 8)

                Divider()
            }

            let account = appModel.accounts[appModel.selectedAccountIndex]
            if account.isSetupComplete {
                UsagePopoverView(accountModel: account, onRequestClose: onRequestClose)
            } else {
                SetupWizardView(accountModel: account)
            }
        }
    }
}
