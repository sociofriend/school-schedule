import SwiftUI

/// Shown when a share arrives: what was received first, then where to put it.
struct ShareInboxView: View {
    @Bindable var viewModel: ShareInboxViewModel
    let package: SharePackage

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 8) {
                        Text("🎁").font(.system(size: 56)).ambient(.sway)
                        Text(headline).font(.title3.bold()).multilineTextAlignment(.center)
                        Text([package.sender.isEmpty ? nil : "Ուղարկեց՝ \(package.sender)", package.sentAt.armenianRelativeDay()]
                            .compactMap { $0 }.joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                switch package.content {
                case .task(let task): taskSections(task)
                case .timetable(let timetable): timetableSections(timetable)
                case .note(let note): noteSections(note)
                case .dayLessons(let day): dayLessonsSections(day)
                }
            }
            .navigationTitle("Ստացված")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Չեմ ուզում", action: viewModel.decline) }
                ToolbarItem(placement: .confirmationAction) { Button("Ավելացնել", action: viewModel.accept) }
            }
        }
        .interactiveDismissDisabled()
    }

    private var headline: String {
        switch package.content {
        case .task: "Քեզ առաջադրանք են ուղարկել"
        case .timetable: "Քեզ դասացուցակ են ուղարկել"
        case .note: "Քեզ գրառում են ուղարկել"
        case .dayLessons: "Քեզ օրվա դասեր են ուղարկել"
        }
    }

    @ViewBuilder private func taskSections(_ task: SharePackage.Task) -> some View {
        Section("Ինչ է ստացվել") {
            receivedRow(subject: task.subject, title: task.title, day: task.dueDate)
        }
        Section {
            subjectPicker
                .onChange(of: viewModel.subject) { viewModel.subjectChanged() }
            DatePicker("Ժամկետ", selection: $viewModel.due, displayedComponents: .date)
        } header: {
            Text("Որտե՞ղ դնենք")
        } footer: {
            Text(placementFooter(default: "Առարկան ընտրելիս ժամկետը կդառնա այդ առարկայի հաջորդ դասը։"))
        }
    }

    @ViewBuilder private func noteSections(_ note: SharePackage.Note) -> some View {
        Section("Ինչ է ստացվել") {
            receivedRow(subject: note.subject, title: note.text.isEmpty ? "Գրառում" : note.text, day: note.day)
            if !note.attachments.isEmpty {
                Label("\(note.attachments.count) կցված ֆայլ/նկար", systemImage: "paperclip")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        Section {
            subjectPicker
            DatePicker("Դասի օրը", selection: $viewModel.due, displayedComponents: .date)
        } header: {
            Text("Որտե՞ղ դնենք")
        } footer: {
            Text(placementFooter(default: "Կպահվի այդ օրվա դասի գրառումներում։"))
        }
    }

    @ViewBuilder private func dayLessonsSections(_ day: SharePackage.DayLessons) -> some View {
        Section("Ինչ է ստացվել") {
            ForEach(day.entries.sorted { $0.period < $1.period }, id: \.self) { entry in
                HStack(spacing: 12) {
                    Text("\(entry.period).").monospacedDigit().foregroundStyle(.secondary)
                    SubjectIcon(subject: entry.subject, size: 28)
                    Text(entry.subject)
                    Spacer()
                    if let range = day.periods[entry.period] {
                        Text(PeriodRange.format(range.start)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        Section {
            Picker("Օր", selection: $viewModel.weekday) {
                ForEach(Weekday.schoolWeek, id: \.self) { Text(Weekday.name($0)).tag($0) }
            }
        } header: {
            Text("Որտե՞ղ դնենք")
        } footer: {
            Text("Նույն համարի ժամերը կփոխարինվեն, մյուս դասերդ կմնան։")
        }
    }

    private func receivedRow(subject: String, title: String, day: Date) -> some View {
        HStack(spacing: 14) {
            SubjectIcon(subject: subject, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline).lineLimit(4)
                Text([subject, day.armenianRelativeDay()].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var subjectPicker: some View {
        Picker("Առարկա", selection: $viewModel.subject) {
            Text("Առանց առարկայի").tag("")
            ForEach(viewModel.subjectOptions, id: \.self) { name in
                Text(name == viewModel.newSubject ? "\(name) (նոր)" : name).tag(name)
            }
        }
    }

    private func placementFooter(default text: String) -> String {
        var lines: [String] = []
        if viewModel.newSubject != nil { lines.append("Այս առարկան չկա քո դասացուցակում․ ընտրիր քո առարկան կամ թող այսպես։") }
        if viewModel.dayWasMoved { lines.append("Ուղարկողի օրն արդեն անցել է, առաջարկում ենք առարկայի հաջորդ դասը։") }
        return lines.isEmpty ? text : lines.joined(separator: "\n")
    }

    @ViewBuilder private func timetableSections(_ timetable: Timetable) -> some View {
        ForEach(Weekday.schoolWeek.filter { day in timetable.entries.contains { $0.weekday == day } }, id: \.self) { weekday in
            Section(Weekday.name(weekday)) {
                ForEach(timetable.entries.filter { $0.weekday == weekday }.sorted { $0.period < $1.period }, id: \.self) { entry in
                    HStack(spacing: 12) {
                        Text("\(entry.period).").monospacedDigit().foregroundStyle(.secondary)
                        SubjectIcon(subject: entry.subject, size: 28)
                        Text(entry.subject)
                        Spacer()
                        if let range = timetable.periods[entry.period] {
                            Text(PeriodRange.format(range.start)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        Section {
            if viewModel.hasOwnTimetable {
                Picker("Ինչ անենք", selection: $viewModel.mode) {
                    Text("Փոխարինել իմը").tag(ShareInboxViewModel.TimetableMode.replace)
                    Text("Լրացնել դատարկ ժամերը").tag(ShareInboxViewModel.TimetableMode.merge)
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            if viewModel.mode == .replace, !timetable.periods.isEmpty {
                Toggle("Վերցնել դասաժամերն էլ", isOn: $viewModel.takesBellTimes)
            }
        } header: {
            Text("Որտե՞ղ դնենք")
        } footer: {
            if viewModel.hasOwnTimetable {
                Text(viewModel.mode == .replace
                     ? "Քո դասացուցակը կփոխարինվի ստացվածով։"
                     : "Քո դասերը կմնան, ստացվածից կավելանան միայն ազատ ժամերի դասերը։")
            } else {
                Text("Սա կդառնա քո դասացուցակը։ Հետո կարող ես խմբագրել Կարգավորումներում։")
            }
        }
    }
}
