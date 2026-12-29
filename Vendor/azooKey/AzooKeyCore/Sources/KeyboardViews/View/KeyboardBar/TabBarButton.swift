//
//  TabBarButton.swift
//
//
//  Created by miwa on 2023/10/05.
//

import SwiftUI

struct TabBarButton<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(\.userActionManager) private var action
    @EnvironmentObject private var variableStates: VariableStates
    var body: some View {
        KeyboardBarButton<Extension>(label: .systemImage("ellipsis")) {
            self.action.registerAction(.setTabBar(.toggle), variableStates: variableStates)
        }
    }
}
