import SwiftUI

/// New homework form, shared by the Study hub and Today.
struct AddTaskSheet: View {
    @Bindable var viewModel: TasksViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Ինչ անել", text: $viewModel.draftTitle)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit { focused = false }
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach(TasksViewModel.quickTitles, id: \.self) { title in
                                Button(title) { viewModel.draftTitle = title }
                                    .buttonStyle(.bordered).buttonBorderShape(.capsule)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
                Picker("Առարկա", selection: $viewModel.draftSubject) {
                    Text("Առանց առարկայի").tag("")
                    ForEach(viewModel.subjects, id: \.self) { Text($0).tag($0) }
                }
                .onChange(of: viewModel.draftSubject) { viewModel.subjectChanged() }
                DatePicker("Ժամկետ", selection: $viewModel.draftDue, displayedComponents: .date)
            }
            .navigationTitle("Նոր անելիք")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDismissable()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Չեղարկել") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Պահել") {
                        viewModel.saveDraft()
                        dismiss()
                    }
                    .disabled(viewModel.draftTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium, .large])
    }
}
