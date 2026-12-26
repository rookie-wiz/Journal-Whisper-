//
//  DeleteConfirmation.swift
//  Journal-Whisper
//

import SwiftUI

extension View {
    /// Asks before deleting, with Delete and Cancel buttons. Attach it to the
    /// row or button being acted on: the popup points at the view it's on.
    func deleteConfirmation(
        _ title: String,
        message: String,
        isPresented: Binding<Bool>,
        onDelete: @escaping () -> Void
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, titleVisibility: .visible) {
            Button("Delete", role: .destructive, action: onDelete)
                .accessibilityIdentifier("confirmDelete")
            // No cancel role: iOS hides those when the dialog is a popup.
            Button("Cancel") {}
                .accessibilityIdentifier("cancelDelete")
        } message: {
            Text(message)
        }
    }
}

extension Binding where Value == Bool {
    /// True while `pending` holds `item`; setting it to false clears `pending`.
    init<Item: Equatable>(_ pending: Binding<Item?>, is item: Item) {
        self.init(
            get: { pending.wrappedValue == item },
            set: { if !$0, pending.wrappedValue == item { pending.wrappedValue = nil } }
        )
    }
}
