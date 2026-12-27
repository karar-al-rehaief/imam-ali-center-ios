import SwiftUI
import MessageUI
import UniformTypeIdentifiers
import SafariServices

private let office = "admin@imamalicenter.org"

private struct Library: Decodable {
    struct Page: Decodable {
        let title, subject: String
        let hero: String?
        let blocks: [[String]]
        let fields: [Question]
    }
    struct Service: Decodable {
        let questions: [Question]
        let topics, detailTopics: [String]?
    }
    struct Rate: Decodable {
        let name: String
        let amount: Int
        let capacity: Int?
    }
    let pages: [String: Page]
    let photos: [[String]]
    let videos: [String]
    let services: [String: Service]
    let halls, extras: [String: Rate]
    static let shared: Library? = {
        guard let file = Bundle.main.url(forResource: "Center", withExtension: "json", subdirectory: "Content"),
              let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Library.self, from: data)
    }()
}

private struct Question: Decodable, Identifiable {
    struct Condition: Decodable { let field, value: String }
    let name, label: String
    var type: String?
    var required: Bool?
    var options: [String]?
    var section, help: String?
    var showIf: Condition?
    var max, min, maxValue: Int?
    var id: String { name }
}

private func destinationKey(_ url: URL) -> String {
    let path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    return path.isEmpty ? url.fragment ?? "" : path
}

private struct Provider: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

struct DetailReader: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var open
    let url: URL
    @State private var path: [URL] = []
    @State private var provider: Provider?
    @State private var missing = false

    var body: some View {
        NavigationStack(path: $path) {
            screen(url).navigationDestination(for: URL.self) { screen($0) }
        }
        .tint(CenterInk.pine)
        .sheet(item: $provider) { item in ProviderView(url: item.url).ignoresSafeArea() }
        .alert("Unable to open this link", isPresented: $missing) {
            Button("OK") {}
        } message: { Text("You can reach the Center at " + office + ".") }
    }

    private func screen(_ target: URL) -> some View {
        let key = destinationKey(target)
        return Group {
            if key == "prayer-times" {
                PrayerScreen(open: follow)
            } else if key == "events" || key == "programs" {
                ProgramsScreen(open: follow)
            } else if key == "contact" && target.fragment == nil {
                VisitScreen(open: follow)
            } else if let library = Library.shared, let page = library.pages[key] {
                CenterArticle(library: library, page: page, url: target, follow: follow)
                    .id(target)
            } else {
                ContentUnavailableView("Information unavailable", systemImage: "book.closed", description: Text(office))
            }
        }
        .navigationTitle(Library.shared?.pages[key]?.title ?? "Imam Ali Center")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(CenterInk.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.accessibilityLabel("Close")
            }
        }
    }

    private func follow(_ destination: URL) {
        if ["imamalicenter.org", "www.imamalicenter.org"].contains(destination.host?.lowercased() ?? "") {
            if destinationKey(destination).isEmpty { dismiss() }
            else { path.append(destination) }
        } else if destination.scheme == "https" && destination.host != "maps.google.com" {
            provider = Provider(url: destination)
        } else {
            open(destination) { if !$0 { missing = true } }
        }
    }
}

private struct ProviderView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

func localImage(_ name: String) -> UIImage? {
    guard let file = Bundle.main.url(forResource: name, withExtension: nil, subdirectory: "Content/assets") else { return nil }
    return UIImage(contentsOfFile: file.path)
}

private struct CenterArticle: View {
    let library: Library
    let page: Library.Page
    let url: URL
    let follow: (URL) -> Void
    @State private var photoIndex: Int?
    private var key: String { destinationKey(url) }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if url.fragment == nil, let name = page.hero, let image = localImage(name), !["hall-rental","service-request","contact","hijri-calendar","gallery"].contains(key) {
                    Color.clear.aspectRatio(1.9, contentMode: .fit)
                        .overlay { Image(uiImage: image).resizable().scaledToFill() }
                        .clipShape(RoundedRectangle(cornerRadius: 16)).accessibilityHidden(true)
                }
                if !page.fields.isEmpty && !page.blocks.isEmpty && key != "newsletter" && key != "contact" && url.fragment == nil {
                    NavigationLink(value: centerURL("/" + key + "/#application")) {
                        ActionLabel(title: key == "staff" ? "Volunteer" : "Make an inquiry", symbol: "square.and.pencil")
                    }
                }
                if url.fragment != "application" && url.fragment != "volunteer" {
                    if key == "calendar" { DualCalendar() }
                    ForEach(page.blocks.indices, id: \.self) { i in
                        block(page.blocks[i])
                    }
                }
                if !page.fields.isEmpty {
                    NativeRequest(library: library, page: page, url: url)
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 18)
            .frame(maxWidth: 680).frame(maxWidth: .infinity)
        }
        .background(CenterInk.paper).foregroundStyle(CenterInk.pine)
        .fullScreenCover(isPresented: Binding(get: { photoIndex != nil }, set: { if !$0 { photoIndex = nil } })) {
            GalleryViewer(photos: library.photos, start: photoIndex ?? 0)
        }
    }

    @ViewBuilder private func block(_ item: [String]) -> some View {
        let text = item[1]
        switch item[0] {
        case "h1", "h2", "h3", "h4":
            Text(text).font(.system(item[0] == "h1" ? .largeTitle : item[0] == "h2" ? .title : .title2, design: .serif, weight: .medium))
                .padding(.top, 6).accessibilityAddTraits(.isHeader)
        case "eyebrow":
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(CenterInk.rust).padding(.top, 5)
        case "strong": Text(text).font(.headline)
        case "arabic":
            Text(text).font(.title2).lineSpacing(10).frame(maxWidth: .infinity, alignment: .trailing)
                .multilineTextAlignment(.trailing).textSelection(.enabled)
        case "blockquote":
            Text(text).font(.system(.title3, design: .serif)).italic().lineSpacing(5)
                .padding(16).background(CenterInk.gold.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
        case "bullet": HStack(alignment: .top) { Text("•"); Text(text).lineSpacing(4) }
        case "image":
            if let image = localImage(text) {
                Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 350)
                    .clipShape(RoundedRectangle(cornerRadius: 14)).accessibilityLabel(item[2])
            }
        case "link":
            let target = centerURL(item[2])
            Button { follow(target) } label: {
                ActionLabel(title: text, symbol: target.scheme == "mailto" ? "envelope" : target.scheme == "tel" ? "phone" : target.host == "imamalicenter.org" ? "arrow.right" : "arrow.up.right")
            }.buttonStyle(.plain)
        case "calendar": DualCalendar()
        case "gallery":
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                ForEach(library.photos.indices, id: \.self) { i in
                    let photo = library.photos[i]
                    if let image = localImage(photo[0]) {
                        Button { photoIndex = i } label: {
                            Color.clear.aspectRatio(1, contentMode: .fit)
                                .overlay { Image(uiImage: image).resizable().scaledToFill() }
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }.buttonStyle(.plain).accessibilityLabel(photo[1])
                    }
                }
            }
        case "videos":
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145))]) {
                ForEach(Array(library.videos.enumerated()), id: \.element) { number, id in
                    Button { follow(URL(string: "https://www.youtube.com/watch?v=" + id)!) } label: {
                        VStack(alignment: .leading) {
                            Color.clear.aspectRatio(1.35, contentMode: .fit).overlay {
                                AsyncImage(url: URL(string: "https://i.ytimg.com/vi/" + id + "/hqdefault.jpg")) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: { CenterInk.pine }
                            }.clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay { Image(systemName: "play.circle.fill").font(.largeTitle).foregroundStyle(.white, .black.opacity(0.65)) }
                            Text("IAC Short \(number + 1)").font(.headline).padding(.bottom, 8)
                        }
                    }.buttonStyle(.plain)
                }
            }
        default: Text(text).font(.body).lineSpacing(4).textSelection(.enabled)
        }
    }
}

private struct ActionLabel: View {
    let title, symbol: String
    var body: some View {
        HStack(spacing: 12) {
            Text(title).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: symbol).accessibilityHidden(true)
        }
        .padding(.horizontal, 15).padding(.vertical, 10).frame(minHeight: 52)
        .foregroundStyle(.white).background(CenterInk.pine, in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct GalleryViewer: View {
    let photos: [[String]]
    @State private var index: Int
    @Environment(\.dismiss) private var dismiss
    init(photos: [[String]], start: Int) {
        self.photos = photos
        _index = State(initialValue: start)
    }
    var body: some View {
        VStack {
            HStack {
                Text("\(index + 1) of \(photos.count)")
                Spacer()
                Button("Done") { dismiss() }.frame(minHeight: 48)
            }
            ZoomablePhoto(name: photos[index][0], description: photos[index][1]).id(index)
            Text(photos[index][1]).font(.body)
            HStack {
                Button { index = (index + photos.count - 1) % photos.count } label: { Image(systemName: "arrow.left").frame(width: 52, height: 52) }.accessibilityLabel("Previous photo")
                Spacer()
                Button { index = (index + 1) % photos.count } label: { Image(systemName: "arrow.right").frame(width: 52, height: 52) }.accessibilityLabel("Next photo")
            }
        }.padding(.horizontal, 18).background(.black).foregroundStyle(.white).tint(.white)
    }
}

private struct DualCalendar: View {
    @State private var selection = Date()
    @State private var adding: WeeklyMeeting?
    private let calendar = SpringfieldClock.calendar
    private var lunarDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.calendar = Calendar(identifier: .islamicUmmAlQura)
        formatter.timeZone = SpringfieldClock.zone
        formatter.dateFormat = "d MMMM y G"
        return formatter.string(from: selection)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(lunarDate).font(.system(.title, design: .serif)).accessibilityAddTraits(.isHeader)
            HStack {
                Text(selection.formatted(Date.FormatStyle(timeZone: SpringfieldClock.zone).weekday().day().month().year()))
                Spacer()
                Button("Today") { selection = Date() }.frame(minHeight: 48)
            }
            DatePicker("Date", selection: $selection, displayedComponents: .date)
                .datePickerStyle(.graphical).environment(\.timeZone, SpringfieldClock.zone).environment(\.calendar, calendar)
            ForEach(WeeklyMeeting.regular.filter { $0.weekday == calendar.component(.weekday, from: selection) }) { event in
                Button { adding = event } label: {
                    ActionLabel(title: event.name + " · " + event.timeLabel, symbol: "calendar.badge.plus")
                }.disabled(calendar.startOfDay(for: selection) < calendar.startOfDay(for: Date()))
            }
        }.sheet(item: $adding) { meeting in
            MeetingCalendarEditor(meeting: meeting, selectedDay: selection) { adding = nil }
        }
    }
}

private struct NativeRequest: View {
    let library: Library
    let page: Library.Page
    let url: URL
    @State private var answers: [String: String] = [:]
    @State private var extras: Set<String> = []
    @State private var documents: [String: [Attachment]] = [:]
    @State private var uploading: Question?
    @State private var showFiles = false
    @State private var consent = false
    @State private var reviewing = false
    @State private var verification: Verification?
    @State private var code = ""
    @State private var error = ""
    @State private var receipt = ""
    @State private var sending = false
    @State private var requestID = UUID()
    @State private var showMail = false
    @State private var initialized = false
    @Environment(\.openURL) private var openURL

    private var key: String { destinationKey(url) }
    private var hall: Bool { key == "hall-rental" || answers["service"] == "rent-a-hall" }
    private var service: String { hall ? "rent-a-hall" : answers["service"] ?? "" }
    private var submits: Bool { key == "service-request" || hall }
    private var subject: String {
        switch key {
        case "newsletter": return "Weekly newsletter signup"
        case "staff": return "Volunteer inquiry"
        default: return page.subject
        }
    }
    private let serviceNames = ["marriage":"Marriage & Nikah", "divorce":"Divorce guidance", "funeral":"Funeral & bereavement", "consultation":"Consultation", "membership":"Membership", "religious-question":"Ask a religious question", "rent-a-hall":"Hall rental"]
    private var questions: [Question] {
        if hall {
            var all = library.pages["hall-rental"]?.fields ?? []
            if key == "service-request", let selector = page.fields.first { all.insert(selector, at: 0) }
            return all.filter { $0.name != "kitchenUse" || answers["kitchenNeeded"] == "Yes" }
        }
        guard key == "service-request", let config = library.services[service] else { return page.fields }
        var all = page.fields.filter { $0.name != "message" }
        if let choices = config.topics, !choices.isEmpty {
            all.append(Question(name: "topic", label: "Type of support", type: "select", required: true, options: choices))
        }
        if ["marriage","consultation"].contains(service) {
            all.append(Question(name: "date", label: "Preferred date", type: "date"))
        }
        if ["consultation","religious-question"].contains(service) {
            all.append(Question(name: "professional", label: "Preferred professional or scholar"))
        }
        if config.detailTopics?.contains(answers["topic"] ?? "") ?? true {
            all.append(contentsOf: config.questions.filter { question in
                guard let condition = question.showIf else { return true }
                return answers[condition.field] == condition.value
            })
        }
        all.append(Question(name: "message", label: service == "religious-question" ? "Your question" : "Brief message", type: "textarea", required: service == "religious-question"))
        return all
    }

    private var message: String {
        if key == "newsletter" { return "Please add " + (answers["email"] ?? "") + " to the IAC weekly newsletter." }
        return questions.compactMap { q -> String? in
            guard let value = answers[q.name], !value.isEmpty else { return nil }
            return q.label + ": " + value
        }.joined(separator: "\n\n")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !receipt.isEmpty {
                Label("Request received", systemImage: "checkmark.circle.fill").font(.title2)
                Text(receipt).textSelection(.enabled)
                if hall { Text("Contact the Center to arrange payment and confirm your booking.") }
            } else if reviewing {
                review
            } else {
                if hall {
                    Text("Confirm dates with the Center before booking. Send your request here and arrange payment with staff.")
                    Link("Call (571) 426-2893", destination: URL(string: "tel:+15714262893")!).frame(minHeight: 48)
                }
                Text("Required fields are marked with an asterisk.").font(.subheadline).foregroundStyle(CenterInk.muted)
                ForEach(questions) { question in field(question) }
                if submits {
                    Toggle("I consent to sharing these details with Imam Ali Center for this request.", isOn: $consent)
                }
                Button { prepare() } label: {
                    ActionLabel(title: submits ? "Review request" : "Review email", symbol: "arrow.right")
                }.buttonStyle(.plain)
            }
            if !error.isEmpty { Text(error).foregroundStyle(CenterInk.rust).textSelection(.enabled) }
        }
        .onAppear {
            guard !initialized else { return }
            initialized = true
            let query = URLComponents(url: url, resolvingAgainstBaseURL: true)?.queryItems ?? []
            for item in query {
                if item.name == "service", let value = item.value, serviceNames[value] != nil { answers["service"] = value }
                if item.name == "hall", let id = item.value { answers["topic"] = library.halls[id]?.name }
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.pdf, .jpeg, .png, .webP], allowsMultipleSelection: true) { result in
            defer { uploading = nil }
            guard let field = uploading, case let .success(files) = result else { return }
            do {
                guard files.count <= 2 else { throw RequestProblem("Choose up to two files per question.") }
                let added = try files.map(Attachment.init)
                var copy = documents
                copy[field.name] = added
                let total = copy.values.flatMap { $0 }
                guard total.count <= 10, total.reduce(0, { $0 + $1.data.count }) <= 10 * 1024 * 1024 else {
                    throw RequestProblem("Choose up to 10 files totaling 10 MB or less.")
                }
                documents = copy
                error = ""
            } catch { self.error = error.localizedDescription }
        }
        .sheet(isPresented: $showMail) {
            MailDraft(subject: subject, message: message) { result in
                showMail = false
                if result == .sent { reviewing = false; answers = [:]; error = "Email sent." }
                if result == .failed { error = "Mail could not send the message. You can copy the details below." }
            }
        }
    }

    private func binding(_ question: Question) -> Binding<String> {
        Binding(get: { answers[question.name] ?? "" }, set: { value in
            if question.name == "service" || (question.name == "topic" && !hall) {
                let common = ["name", "email", "phone", "first", "last", "service"]
                answers = answers.filter { common.contains($0.key) }
                documents = [:]
                extras = []
                consent = false
            }
            answers[question.name] = value
        })
    }

    @ViewBuilder private func field(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let section = q.section { Text(section).font(.title2.bold()).padding(.top, 12) }
            Text(q.label + (q.required == true ? " *" : "")).font(.headline)
            if let help = q.help { Text(help).font(.subheadline).foregroundStyle(CenterInk.muted) }
            if q.name == "extra" {
                ForEach(library.extras.keys.sorted(), id: \.self) { id in
                    if let rate = library.extras[id] {
                        Toggle(rate.name + " · " + price(rate.amount), isOn: Binding(get: { extras.contains(id) }, set: { enabled in
                            if enabled { extras.insert(id) } else { extras.remove(id) }
                        })).frame(minHeight: 48)
                    }
                }
            } else if let options = q.options, !options.isEmpty {
                Menu {
                    ForEach(options, id: \.self) { option in
                        Button(q.name == "service" ? serviceNames[option] ?? option : option) { binding(q).wrappedValue = option }
                    }
                } label: {
                    HStack {
                        let value = answers[q.name] ?? ""
                        Text(value.isEmpty ? "Choose an option" : q.name == "service" ? serviceNames[value] ?? value : value)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                    }.padding(14).frame(minHeight: 52).background(.white, in: RoundedRectangle(cornerRadius: 10))
                }.accessibilityLabel(q.label).accessibilityValue(answers[q.name] ?? "Choose an option")
            } else if q.type == "file" {
                Button { uploading = q; showFiles = true } label: { Label("Choose files", systemImage: "paperclip").frame(minHeight: 48) }
                Text("PDF, JPG, PNG or WebP · Up to two files, 5 MB each.").font(.footnote)
                if let files = documents[q.name] {
                    Text(files.map(\.name).joined(separator: ", "))
                    Button("Remove attachments") { documents[q.name] = nil }.frame(minHeight: 44)
                }
            } else if q.type == "date" || q.type == "time" {
                let format = inputFormat(q.type == "time")
                if let date = answers[q.name].flatMap({ format.date(from: $0) }) {
                    DatePicker(q.label, selection: Binding(get: { date }, set: { answers[q.name] = format.string(from: $0) }), displayedComponents: q.type == "time" ? .hourAndMinute : .date)
                        .labelsHidden().environment(\.timeZone, SpringfieldClock.zone).frame(minHeight: 48)
                    if q.required != true { Button("Clear date") { answers[q.name] = nil }.frame(minHeight: 44) }
                } else {
                    Button(q.type == "time" ? "Set time" : "Set date") { answers[q.name] = format.string(from: Date()) }.frame(minHeight: 48)
                }
            } else {
                TextField(q.label, text: binding(q), axis: q.type == "textarea" ? .vertical : .horizontal)
                    .lineLimit(q.type == "textarea" ? 3...12 : 1...1)
                    .keyboardType(q.type == "email" ? .emailAddress : q.type == "tel" ? .phonePad : q.type == "number" ? .numberPad : .default)
                    .textInputAutocapitalization(q.type == "email" ? .never : .sentences)
                    .autocorrectionDisabled(q.type == "email")
                    .padding(14).frame(minHeight: 52).background(.white, in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    private func inputFormat(_ time: Bool) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = SpringfieldClock.zone
        formatter.dateFormat = time ? "HH:mm" : "yyyy-MM-dd"
        return formatter
    }

    private func price(_ amount: Int) -> String {
        (Double(amount) / 100).formatted(.currency(code: "USD"))
    }

    private func prepare() {
        error = ""
        for q in questions {
            let value = (answers[q.name] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if value.isEmpty && q.required == true { error = "Please complete “" + q.label + "”."; return }
            if q.type == "email" && !value.isEmpty && value.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) == nil {
                error = "Enter a valid email for “" + q.label + "”."; return
            }
            if let max = q.max, value.count > max { error = q.label + " allows up to \(max) characters."; return }
            if q.type == "number" && !value.isEmpty {
                guard let n = Int(value), n >= q.min ?? 0, n <= q.maxValue ?? 10000 else { error = "Check " + q.label + "."; return }
            }
        }
        if hall {
            let start = (answers["eventFirstDay"] ?? "") + (answers["eventStartTime"] ?? "")
            let end = (answers["eventLastDay"] ?? "") + (answers["eventEndTime"] ?? "")
            guard start < end else { error = "The event must end after it starts."; return }
            guard let hallRate, let count = Int(answers["attendees"] ?? ""), count > 0, count <= (hallRate.capacity ?? 200) else {
                error = "Check the number of guests against the hall capacity."; return
            }
        }
        guard !submits || consent else { error = "Please confirm your consent before continuing."; return }
        reviewing = true
    }

    private var hallRate: Library.Rate? { library.halls.values.first { $0.name == answers["topic"] } }

    @ViewBuilder private var review: some View {
        Text(submits ? "Review request" : "Review email").font(.title2.bold())
        if !submits { Text("To: " + office).textSelection(.enabled) }
        Text(message).textSelection(.enabled)
        if let rate = hallRate, hall {
            ForEach(extras.sorted(), id: \.self) { id in Text(library.extras[id]?.name ?? id) }
            Text("Estimated rental · " + price(rate.amount + extras.compactMap { library.extras[$0]?.amount }.reduce(0,+))).font(.headline)
            Text("Staff will confirm availability and payment arrangements.")
        }
        ForEach(documents.keys.sorted(), id: \.self) { key in Text(documents[key]?.map(\.name).joined(separator: ", ") ?? "") }
        Button("Edit details") { reviewing = false; error = ""; verification = nil; code = "" }.frame(minHeight: 48).disabled(sending)
        if submits {
            if let verification, let image = verification.image {
                Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: 240).accessibilityLabel("Verification image")
                TextField("Enter the five characters", text: $code).textInputAutocapitalization(.characters)
                    .autocorrectionDisabled().padding(14).background(.white, in: RoundedRectangle(cornerRadius: 10))
            }
            Button("New verification image") { Task { await loadImage() } }.frame(minHeight: 48).disabled(sending)
            Button { Task { await submit() } } label: {
                ActionLabel(title: sending ? "Please wait…" : "Submit request", symbol: "paperplane")
            }.disabled(sending || verification == nil || code.count != 5)
                .task { if verification == nil { await loadImage() } }
        } else {
            Button { compose() } label: { ActionLabel(title: "Open email draft", symbol: "envelope") }
            Button("Copy message") { UIPasteboard.general.string = message; error = "Message copied." }.frame(minHeight: 48)
        }
    }

    private func compose() {
        if MFMailComposeViewController.canSendMail() { showMail = true; return }
        var destination = URLComponents()
        destination.scheme = "mailto"
        destination.path = office
        destination.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: message)]
        if let link = destination.url {
            openURL(link) { if !$0 { error = "Copy this message and email it to " + office + "." } }
        }
    }

    private func loadImage() async {
        guard !sending else { return }
        sending = true
        defer { sending = false }
        verification = nil
        code = ""
        do { verification = try await CenterSubmission.challenge() }
        catch { self.error = "Connect to load verification or contact " + office + "." }
    }

    private func submit() async {
        guard !sending, let verification else { return }
        sending = true
        let keys = Set(questions.map(\.name)).subtracting(["service","extra"])
        let fields = answers.filter { keys.contains($0.key) }
        do {
            let response = try await CenterSubmission.send(id: requestID, service: service, fields: fields, files: documents, extras: extras, challenge: verification.id, code: code)
            receipt = "Reference: " + response
            error = ""
            documents = [:]
            answers = [:]
            sending = false
        } catch {
            self.error = error.localizedDescription
            sending = false
            await loadImage()
        }
    }
}

private struct RequestProblem: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

private struct Attachment {
    let name, mime: String
    let data: Data
    init(_ file: URL) throws {
        let access = file.startAccessingSecurityScopedResource()
        defer { if access { file.stopAccessingSecurityScopedResource() } }
        guard let type = UTType(filenameExtension: file.pathExtension), [.png,.jpeg,.webP,.pdf].contains(type),
              let mimeType = type.preferredMIMEType, let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size > 0, size <= 5 * 1024 * 1024 else { throw RequestProblem("Choose a supported file up to 5 MB.") }
        mime = mimeType
        name = file.lastPathComponent.replacingOccurrences(of: #"[\r\n"\\]"#, with: "_", options: .regularExpression)
        data = try Data(contentsOf: file)
    }
}

private struct Verification: Decodable {
    let id: String
    let image: UIImage?
    enum CodingKeys: CodingKey { case id, image }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        let string = try values.decode(String.self, forKey: .image)
        guard let payload = string.split(separator: ",").last, let data = Data(base64Encoded: String(payload)),
              let decoded = UIImage(data: data) else { throw URLError(.cannotDecodeContentData) }
        image = decoded
    }
}

private final class CenterSubmission: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    static func challenge() async throws -> Verification {
        let request = URLRequest(url: centerURL("/api/captcha"), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        let (data, response) = try await URLSession.shared.data(for: request, delegate: CenterSubmission())
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Verification.self, from: data)
    }

    static func send(id: UUID, service: String, fields: [String: String], files: [String: [Attachment]], extras: Set<String>,
                     challenge: String, code: String) async throws -> String {
        var request = URLRequest(url: centerURL("/api/service-requests"), timeoutInterval: 35)
        request.httpMethod = "POST"
        var payload: [String: Any] = ["id": id.uuidString.lowercased(), "service": service, "fields": fields,
            "consent": true, "captchaId": challenge, "captchaAnswer": code]
        if service == "rent-a-hall" {
            payload["extras"] = extras.sorted()
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        } else {
            let boundary = UUID().uuidString
            request.setValue("multipart/form-data; boundary=" + boundary, forHTTPHeaderField: "Content-Type")
            var body = Data()
            func append(_ string: String) { body.append(contentsOf: string.utf8) }
            append("--\(boundary)\r\nContent-Disposition: form-data; name=\"request\"\r\n\r\n")
            body.append(try JSONSerialization.data(withJSONObject: payload))
            for (field, attachments) in files {
                for file in attachments {
                    append("\r\n--\(boundary)\r\nContent-Disposition: form-data; name=\"document:\(field)\"; filename=\"\(file.name)\"\r\nContent-Type: \(file.mime)\r\n\r\n")
                    body.append(file.data)
                }
            }
            append("\r\n--\(boundary)--\r\n")
            request.httpBody = body
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request, delegate: CenterSubmission())
        let result = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let reference = result?["reference"] as? String else {
            throw RequestProblem(result?["error"] as? String ?? "The Center could not confirm receipt. Contact " + office + ".")
        }
        return reference
    }
}

private struct MailDraft: UIViewControllerRepresentable {
    let subject, message: String
    let finish: (MFMailComposeResult) -> Void
    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let finish: (MFMailComposeResult) -> Void
        init(finish: @escaping (MFMailComposeResult) -> Void) { self.finish = finish }
        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            finish(result)
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }
    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let draft = MFMailComposeViewController()
        draft.mailComposeDelegate = context.coordinator
        draft.setToRecipients([office])
        draft.setSubject(subject)
        draft.setMessageBody(message, isHTML: false)
        return draft
    }
    func updateUIViewController(_ controller: MFMailComposeViewController, context: Context) {}
}
