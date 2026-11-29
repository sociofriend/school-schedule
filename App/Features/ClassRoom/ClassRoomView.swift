import SwiftUI

/// Laconic shared Class Room: pupils discuss ONLY today's and tomorrow's subjects
/// (insights, homework, notes), while the admin (teacher/parent) sets the default schedule and moderates posts.
struct ClassRoomView: View {
    @State private var classStore = ClassRoomStore()
    let dataStore: DataStore
    @Bindable var profile: ProfileViewModel

    @State private var dayChoice = 0 // 0 = today, 1 = tomorrow
    @State private var expandedSubject: String?
    @State private var draftText = ""
    @State private var draftKind: ClassRoomStore.PostKind = .insight
    @State private var joinCode = ""
    @State private var joinPin = ""
    @State private var newRoomName = ""
    @State private var showsServerConfig = false
    @State private var toast: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    private var targetDate: Date {
        let cal = dataStore.calendar
        let today = cal.startOfDay(for: .now)
        return dayChoice == 0 ? today : (cal.date(byAdding: .day, value: 1, to: today) ?? today)
    }

    private var activeSchedule: Timetable {
        if let roomSchedule = classStore.room?.schedule, !roomSchedule.isEmpty {
            return roomSchedule
        }
        return dataStore.timetable()
    }

    private var daySubjects: [LessonSlot] {
        activeSchedule.slots(on: targetDate, calendar: dataStore.calendar)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let room = classStore.room {
                    roomContent(room)
                } else {
                    joinOrCreateView
                }
            }
            .background { ThemedCanvasBackground() }
            .navigationTitle("Դասարան")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Փակել") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Սերվեր", systemImage: "server.rack") { showsServerConfig = true }
                }
            }
            .alert("Սերվերի հասցե", isPresented: $showsServerConfig) {
                TextField("Օր.՝ https://your-server.onrender.com", text: $classStore.serverURLString)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Պահել") { Task { await classStore.refresh() } }
                Button("Չեղարկել", role: .cancel) {}
            } message: {
                Text("Թող դատարկ՝ տեղային ռեժիմի համար, կամ գրիր ClassServer-ի հասցեն՝ իրական ժամանակում կիսվելու համար։")
            }
            .overlay(alignment: .top) {
                if let toast {
                    Text(toast)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Color.green.gradient, in: .capsule)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.snappy, value: toast)
        }
    }

    // MARK: Join or Create Room

    private var joinOrCreateView: some View {
        Form {
            Section {
                VStack(spacing: 8) {
                    Text("🏫").font(.system(size: 48))
                    Text("Դասարանի ընդհանուր սենյակ")
                        .font(.title3.bold())
                    Text("Կիսվեք այսօրվա և վաղվա դասերի տնայիններով, նշումներով ու մտքերով՝ առանց ավելորդ խառնաշփոթի։")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .listRowBackground(Color.clear)

            Section("Միանալ դասարանին") {
                TextField("Սենյակի կոդը (օր.՝ K7M492)", text: $joinCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                if profile.role == .admin {
                    TextField("Ադմինի PIN (ըստ ցանկության)", text: $joinPin)
                        .keyboardType(.numberPad)
                }
                Button {
                    Task {
                        await classStore.joinRoom(
                            code: joinCode,
                            name: profile.name,
                            emoji: profile.emoji ?? profile.role.emoji,
                            pin: joinPin
                        )
                    }
                } label: {
                    Label("Միանալ", systemImage: "person.badge.plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .disabled(joinCode.trimmingCharacters(in: .whitespaces).isEmpty || classStore.isLoading)
            }

            Section {
                if profile.role == .admin {
                    TextField("Դասարանի անունը (օր.՝ 7Ա դասարան)", text: $newRoomName)
                    Button {
                        Task {
                            let fallback = profile.grade.map { "\($0)-րդ դասարան" } ?? "Իմ դասարանը"
                            await classStore.createRoom(
                                name: newRoomName.trimmingCharacters(in: .whitespaces).isEmpty ? fallback : newRoomName,
                                grade: profile.grade,
                                creatorName: profile.name,
                                creatorEmoji: profile.emoji ?? "👩‍🏫",
                                schedule: dataStore.timetable()
                            )
                        }
                    } label: {
                        Label("Ստեղծել դասարանի սենյակ", systemImage: "plus.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(classStore.isLoading)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Սենյակ ստեղծել և կառավարել կարող է ուսուցիչը կամ ծնողը։")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("Փոխել դերը՝ «Ուսուցիչ կամ ծնող»") {
                            profile.role = .admin
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                }
            } header: {
                Text("Ուսուցչի / ծնողի համար")
            }

            if let msg = classStore.statusMessage {
                Section { Text(msg).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .scrollContentBackground(.hidden)
        .keyboardDismissable()
    }

    // MARK: Active Class Room

    private func roomContent(_ room: ClassRoomStore.Room) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Room Header Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(room.name).font(.title3.bold())
                                if classStore.isAdmin {
                                    Text("👑 Ադմին")
                                        .font(.caption2.weight(.heavy))
                                        .padding(.horizontal, 8).padding(.vertical, 3)
                                        .background(theme.onAccent.opacity(0.22), in: .capsule)
                                }
                            }
                            Text("Կոդ՝ \(room.code) · \(room.members.count) անդամ")
                                .font(.caption.weight(.semibold))
                                .opacity(0.9)
                            if classStore.isAdmin, let pin = classStore.coAdminPin {
                                Text("Համա-ադմինի PIN՝ \(pin)")
                                    .font(.caption2.weight(.semibold))
                                    .opacity(0.85)
                            }
                        }
                        Spacer()
                        ShareLink(item: "Միացիր մեր «\(room.name)» դասարանի սենյակին «Դասացուցակ» հավելվածում՝ կոդ՝ \(room.code)") {
                            Image(systemName: "square.and.arrow.up")
                                .font(.subheadline.weight(.bold))
                                .padding(9)
                                .background(theme.onAccent.opacity(0.22), in: .circle)
                        }
                    }

                    // Schedule sync action
                    HStack(spacing: 8) {
                        if classStore.isAdmin {
                            Button {
                                Task {
                                    await classStore.publishSchedule(dataStore.timetable())
                                    showToast("Դասացուցակը հրապարակվեց ✅")
                                }
                            } label: {
                                Label("Հրապարակել իմ դասացուցակը", systemImage: "arrow.up.doc.fill")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(theme.onAccent.opacity(0.22), in: .capsule)
                            }
                        } else if !room.schedule.isEmpty {
                            Button {
                                dataStore.replaceTimetable(with: room.schedule.entries, periods: room.schedule.periods)
                                showToast("Դասարանի դասացուցակը ներբեռնվեց ✅")
                            } label: {
                                Label("Ներբեռնել դասարանի դասացուցակը", systemImage: "arrow.down.doc.fill")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(theme.onAccent.opacity(0.22), in: .capsule)
                            }
                        }
                        Spacer()
                        Button("Դուրս գալ") { classStore.leaveRoom() }
                            .font(.caption.weight(.semibold))
                            .opacity(0.85)
                    }
                }
                .foregroundStyle(theme.onAccent)
                .padding(16)
                .background(
                    LinearGradient(colors: theme.heroGradient, startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: .rect(cornerRadius: 22, style: .continuous)
                )

                // Strictly Today & Tomorrow switcher
                Picker("Օր", selection: $dayChoice) {
                    Text("Այսօր").tag(0)
                    Text("Վաղը").tag(1)
                }
                .pickerStyle(.segmented)

                if daySubjects.isEmpty {
                    VStack(spacing: 8) {
                        Text("🎈").font(.largeTitle)
                        Text("Այս օրը դասեր չկան").font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(24)
                    .background(theme.surface, in: .rect(cornerRadius: 20, style: .continuous))
                } else {
                    ForEach(daySubjects) { slot in
                        subjectThreadCard(slot)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .refreshable { await classStore.refresh() }
        .keyboardDismissable()
    }

    private func subjectThreadCard(_ slot: LessonSlot) -> some View {
        let posts = classStore.posts(on: targetDate, subject: slot.subject)
        let isOpen = expandedSubject == slot.subject
        let color = SubjectStyle(subject: slot.subject).color

        return VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy) {
                    expandedSubject = isOpen ? nil : slot.subject
                }
            } label: {
                HStack(spacing: 12) {
                    SubjectIcon(subject: slot.subject, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(slot.subject).font(.headline).foregroundStyle(.primary)
                        Text("\(slot.period)-րդ դաս")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !posts.isEmpty {
                        Text("\(posts.count)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(color, in: .capsule)
                    }
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            if isOpen {
                Divider()
                if posts.isEmpty {
                    Text("Դեռ գրառումներ չկան. առաջինը կիսվիր տնայինով կամ մտքով 👇")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(posts) { post in
                        postRow(post)
                    }
                }

                // Laconic composer
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        ForEach(ClassRoomStore.PostKind.allCases) { kind in
                            let selected = draftKind == kind
                            Button {
                                draftKind = kind
                            } label: {
                                Text("\(kind.emoji) \(kind.title)")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(selected ? color : Color.secondary.opacity(0.14), in: .capsule)
                                    .foregroundStyle(selected ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    HStack(spacing: 8) {
                        TextField("Գրիր կարճ…", text: $draftText)
                            .textFieldStyle(.roundedBorder)
                            .submitLabel(.send)
                            .onSubmit { sendPost(for: slot.subject) }
                        Button {
                            sendPost(for: slot.subject)
                        } label: {
                            Image(systemName: "paperplane.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .background(color, in: .circle)
                        }
                        .disabled(draftText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(14)
        .background(theme.surface, in: .rect(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(color.opacity(isOpen ? 0.5 : 0.2), lineWidth: 1)
        )
    }

    private func postRow(_ post: ClassRoomStore.Post) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("\(post.authorEmoji) \(post.authorName)")
                    .font(.caption.weight(.bold))
                if post.isAdminAuthor {
                    Text("👑")
                        .font(.caption2)
                }
                Text("\(post.kind.emoji) \(post.kind.title)")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.14), in: .capsule)
                Spacer()
                if classStore.isAdmin {
                    Button(role: .destructive) {
                        Task { await classStore.deletePost(post) }
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                    }
                }
            }
            Text(post.text).font(.subheadline)
            if post.kind == .homework {
                Button("+ Ավելացնել իմ անելիքներում") {
                    dataStore.addTask(title: post.text, subject: post.subject, due: targetDate)
                    showToast("Ավելացվեց քո անելիքներում ✅")
                }
                .font(.caption2.weight(.bold))
            } else if post.kind == .note {
                Button("+ Պահել իմ գրառումներում") {
                    let note = dataStore.noteCreatingIfNeeded(on: targetDate, subject: post.subject)
                    note.text = note.text.isEmpty ? post.text : "\(note.text)\n\n\(post.text)"
                    dataStore.save()
                    showToast("Պահվեց քո գրառումներում ✅")
                }
                .font(.caption2.weight(.bold))
            }
        }
        .padding(10)
        .background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 12, style: .continuous))
    }

    private func sendPost(for subject: String) {
        let text = draftText
        draftText = ""
        UIApplication.dismissKeyboard()
        Task {
            await classStore.addPost(
                day: targetDate,
                subject: subject,
                kind: draftKind,
                text: text,
                authorName: profile.name,
                authorEmoji: profile.emoji ?? profile.role.emoji
            )
        }
    }

    private func showToast(_ text: String) {
        toast = text
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            if toast == text { toast = nil }
        }
    }
}
