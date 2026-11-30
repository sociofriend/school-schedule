import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

struct TimetableEditorView: View {
    @State private var viewModel: TimetableEditorViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var editMode: EditMode = .inactive
    /// Row whose room is being edited in the alert.
    @State private var roomRowId: UUID?
    @State private var roomDraft = ""
    var onSave: () -> Void = {}

    init(store: DataStore, scanned: ParsedTimetable? = nil, grade: Int? = ProfileStore().grade, onSave: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: TimetableEditorViewModel(store: store, scanned: scanned, grade: grade))
        self.onSave = onSave
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        List {
            Section {
                Picker("Օր", selection: $viewModel.weekday) {
                    ForEach(Weekday.schoolWeek, id: \.self) { Text(Weekday.shortName($0)).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } footer: {
                Text(viewModel.isReviewingScan
                     ? "Ստուգիր ճանաչված դասերը և ուղղիր անհրաժեշտության դեպքում։"
                     : "Քաշիր դասը՝ հերթականությունը փոխելու համար։ Երկար սեղմիր՝ առարկան հեռացնելու և ժամը ազատ թողնելու համար։")
            }

            Section(Weekday.name(viewModel.weekday)) {
                ForEach($viewModel.rows) { $row in
                    let period = (viewModel.rows.firstIndex(of: row) ?? 0) + 1
                    rowView(row: $row, period: period)
                        .draggable(LessonRowDrag(id: row.id))
                        .dropDestination(for: LessonRowDrag.self) { items, _ in
                            guard let sourceId = items.first?.id else { return false }
                            withAnimation(.snappy) { viewModel.moveRow(withId: sourceId, to: row.id) }
                            return true
                        }
                        .contextMenu {
                            Button("Փոխել առարկան", systemImage: "list.bullet") {
                                viewModel.pickerTarget = .row(row.id)
                            }
                            if !row.subject.trimmingCharacters(in: .whitespaces).isEmpty {
                                Button(row.room.isEmpty ? "Ավելացնել սենյակ" : "Փոխել սենյակը", systemImage: "door.left.hand.open") {
                                    roomDraft = row.room
                                    roomRowId = row.id
                                }
                                Button("Հեռացնել առարկան (թողնել ազատ ժամ)", systemImage: "minus.circle", role: .destructive) {
                                    withAnimation(.snappy) { viewModel.clearSubject(for: row.id) }
                                }
                            }
                            Button("Ջնջել ժամը", systemImage: "trash", role: .destructive) {
                                if let index = viewModel.rows.firstIndex(of: row) {
                                    withAnimation(.snappy) { viewModel.delete(at: IndexSet(integer: index)) }
                                }
                            }
                        }
                        .swipeActions {
                            Button("Ջնջել", role: .destructive) {
                                if let index = viewModel.rows.firstIndex(of: row) { viewModel.delete(at: IndexSet(integer: index)) }
                            }
                            if !row.subject.trimmingCharacters(in: .whitespaces).isEmpty {
                                Button("Ազատ ժամ") {
                                    viewModel.clearSubject(for: row.id)
                                }
                                .tint(.orange)
                            }
                        }
                }
                .onMove(perform: viewModel.move)

                Button {
                    viewModel.addRow()
                } label: {
                    Label("Ավելացնել դաս", systemImage: "plus.circle.fill")
                        .font(.headline)
                }
            }

            Section {
                Button("Մաքրել այս օրը", systemImage: "arrow.counterclockwise", role: .destructive) {
                    withAnimation(.snappy) { viewModel.resetCurrentDay() }
                }
                Button("Մաքրել ամբողջ դասացուցակը", systemImage: "trash", role: .destructive) {
                    withAnimation(.snappy) { viewModel.resetAllDays() }
                }
            }
        }
        .navigationTitle(viewModel.isReviewingScan ? "Ստուգում" : "Դասացուցակ")
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDismissable()
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Ավելացնել", systemImage: "plus", action: viewModel.addRow)
                ArmenianEditButton(editMode: $editMode)
                Button("Պահել") {
                    viewModel.save()
                    onSave()
                    dismiss()
                }
                .fontWeight(.semibold)
            }
        }
        .environment(\.editMode, $editMode)
        .alert("Սենյակ", isPresented: Binding(get: { roomRowId != nil }, set: { if !$0 { roomRowId = nil } })) {
            TextField("Օր.՝ 204", text: $roomDraft)
            Button("Պահել") {
                if let id = roomRowId { viewModel.setRoom(roomDraft, for: id) }
            }
            Button("Չեղարկել", role: .cancel) {}
        } message: {
            Text("Դասասենյակի համարը, ցույց է տրվում «Այսօր» էջում։")
        }
        .sheet(item: $viewModel.pickerTarget) { _ in
            SubjectPickerView(grade: viewModel.grade, curriculum: viewModel.curriculumSubjects,
                              own: viewModel.ownSubjects, onPick: viewModel.choose)
        }
    }

    @ViewBuilder
    private func rowView(row: Binding<TimetableEditorViewModel.Row>, period: Int) -> some View {
        let isEmpty = row.wrappedValue.subject.trimmingCharacters(in: .whitespaces).isEmpty
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("\(period).")
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                if let time = viewModel.timeLabel(forPeriod: period) {
                    Text(time)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(width: 36, alignment: .leading)

            if isEmpty {
                Button {
                    viewModel.pickerTarget = .row(row.wrappedValue.id)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle")
                            .foregroundStyle(.tint)
                        Text("Ազատ ժամ · Ավելացնել առարկա")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            } else {
                SubjectIcon(subject: row.wrappedValue.subject, size: 28)
                VStack(alignment: .leading, spacing: 1) {
                    TextField("Առարկա", text: row.subject)
                        .textInputAutocapitalization(.sentences)
                        .submitLabel(.done)
                        .onSubmit { UIApplication.dismissKeyboard() }
                    if !row.wrappedValue.room.isEmpty {
                        Label(row.wrappedValue.room, systemImage: "door.left.hand.open")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Button("Ցանկ") { viewModel.pickerTarget = .row(row.wrappedValue.id) }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .accessibilityLabel("Ընտրել առարկա ցանկից")
            }
        }
        .padding(.vertical, 2)
    }
}

/// Drag payload for reordering rows. A private type (not plain text), so text fields never accept the drop.
private struct LessonRowDrag: Codable, Transferable {
    let id: UUID
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .dasacucakLessonRow)
    }
}

private extension UTType {
    /// Declared in Info.plist (exported type).
    static let dasacucakLessonRow = UTType(exportedAs: "am.dasacucak.lesson-row", conformingTo: .data)
}
