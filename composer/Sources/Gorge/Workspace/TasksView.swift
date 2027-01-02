import SwiftUI

/// The side panel's list of a chat's commands and other tool calls, oldest first.
struct TasksView: View {
    let chat: DeferredChat
    let folder: String

    var body: some View {
        let rows = ChatRow.rows(chat.items).filter(\.isTask)
        if rows.isEmpty {
            PanelMessage(icon: SideTab.Kind.tasks.icon, title: "No background tasks",
                         text: "Commands, searches and other tool calls of this chat are listed here.")
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.Space.xs) {
                    ForEach(rows) { row in
                        if row.items[0].activity != nil {
                            ActivityView(row: row, folder: folder)
                        } else {
                            ToolCard(item: row.items[0])
                        }
                    }
                }
                .padding(Theme.Space.sm)
            }
            .defaultScrollAnchor(.bottom)
            .defaultScrollAnchor(.top, for: .alignment)
        }
    }
}
