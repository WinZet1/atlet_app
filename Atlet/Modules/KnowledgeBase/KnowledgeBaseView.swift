import SwiftUI

struct KnowledgeBaseView: View {
    @State private var searchText = ""
    @State private var selectedTopic: String?

    private let articles = SeedDataLoader.shared.loadArticles()

    private var topics: [String] {
        Array(Set(articles.map(\.topic))).sorted()
    }

    private var filtered: [KnowledgeArticleDTO] {
        articles.filter { article in
            let topicOk = selectedTopic == nil || article.topic == selectedTopic
            let textOk = searchText.isEmpty
                || article.title.localizedCaseInsensitiveContains(searchText)
                || article.summary.localizedCaseInsensitiveContains(searchText)
            return topicOk && textOk
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(title: "Все темы", isSelected: selectedTopic == nil) {
                        selectedTopic = nil
                    }
                    ForEach(topics, id: \.self) { topic in
                        FilterChip(title: topic, isSelected: selectedTopic == topic) {
                            selectedTopic = (selectedTopic == topic) ? nil : topic
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .background(Color.atletSurface)

            List(filtered) { article in
                NavigationLink {
                    ArticleDetailView(article: article)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(article.topic)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Color.atletAccent)
                        Text(article.title)
                            .font(.headline)
                            .foregroundStyle(Color.atletTextPrimary)
                        Text(article.summary)
                            .font(.caption)
                            .foregroundStyle(Color.atletTextSecondary)
                            .lineLimit(2)
                        Label("\(article.readTimeMinutes) мин чтения", systemImage: "book")
                            .font(.caption2)
                            .foregroundStyle(Color.atletTextSecondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .listStyle(.plain)
        }
        .navigationTitle("База знаний")
        .searchable(text: $searchText, prompt: "Поиск статьи")
    }
}

struct ArticleDetailView: View {
    let article: KnowledgeArticleDTO

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(article.topic.uppercased())
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.atletAccent)

                Text(article.title)
                    .font(.title2.weight(.bold))

                Text(article.summary)
                    .font(.subheadline)
                    .foregroundStyle(Color.atletTextSecondary)

                ForEach(article.sections) { sec in
                    AtletCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(sec.heading)
                                .font(.headline)
                            Text(sec.body)
                                .font(.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                if !article.takeaways.isEmpty {
                    AtletCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Ключевые выводы")
                                .font(.headline)
                            ForEach(article.takeaways, id: \.self) { item in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.atletSuccess)
                                        .font(.caption)
                                        .padding(.top, 3)
                                    Text(item)
                                        .font(.subheadline)
                                }
                            }
                        }
                    }
                }

                if !article.sources.isEmpty {
                    AtletCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Научные источники")
                                .font(.subheadline.weight(.bold))
                            ForEach(article.sources, id: \.self) { src in
                                Text("• \(src)")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                        }
                    }
                }
            }
            .padding(AtletMetrics.screenPadding)
        }
        .background(Color.atletBackground)
        .navigationBarTitleDisplayMode(.inline)
    }
}
