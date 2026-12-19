#!/usr/bin/env python3
"""Make the three URL prompts work on iOS 15.4.1.

Run after patch_ios15.py, on the same tree:

    python3 fix_url_prompt.py upstream

Why: on iOS 15.4.1 the SwiftUI `TextField` inside the sheets the port uses for
"添加插件源", "从网址安装插件" and "在线导入" can refuse input: the field stays
empty, and the confirm button (disabled while the field is empty) never turns
active, so the address can be neither typed nor pasted.

The three prompts are switched to a `UIAlertController` with a real
`UITextField`, which always accepts typing and the system paste, and is
prefilled with the first http(s) address found on the pasteboard. The sheets
stay in place for macOS; on iOS they are simply never presented.

Only touches the three prompts; no other behaviour changes.
"""
import pathlib
import sys

ROOT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "upstream")
SRC = ROOT / "Sources" / "Coda"

HELPER = r'''import Foundation

#if os(iOS)
import UIKit

/// A URL prompt that works on iOS 15.
///
/// The SwiftUI sheets the iOS 15 port uses for "添加插件源", "从网址安装插件" and
/// "在线导入" can leave their `TextField` empty or refuse input on iOS 15.4.1, so
/// the confirm button (disabled while the field is empty) never turns active.
/// A `UIAlertController` with a real `UITextField` always accepts typing and the
/// system paste.
enum CompatURLPrompt {
    /// The first http(s) address in `text`, without trailing punctuation; nil when there is none.
    static func firstURL(in text: String) -> String? {
        guard let range = text.range(of: #"https?://[^\s"'<>]+"#, options: .regularExpression) else { return nil }
        let found = String(text[range])
            .trimmingCharacters(in: CharacterSet(charactersIn: "，。、；：）】》\"'>,.;:)]}"))
        return found.isEmpty ? nil : found
    }

    /// Shows the prompt and hands back what was typed, or nil when cancelled.
    @MainActor
    static func ask(title: String,
                    message: String? = nil,
                    placeholder: String = "https://",
                    initial: String = "",
                    confirmTitle: String = "好",
                    completion: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addTextField { field in
            field.placeholder = placeholder
            field.text = initial
            field.keyboardType = .URL
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
            field.clearButtonMode = .whileEditing
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completion(nil) })
        alert.addAction(UIAlertAction(title: confirmTitle, style: .default) { _ in
            completion(alert.textFields?.first?.text)
        })
        guard let top = topViewController() else { completion(nil); return }
        top.present(alert, animated: true)
    }

    @MainActor
    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        let window = scene?.windows.first(where: \.isKeyWindow) ?? scene?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}
#endif
'''

PLUGIN_LINK_OLD = '''                    Button {
                        let clip = (Platform.pasteboardString ?? "")
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        flow.link = clip.hasPrefix("http") ? clip : ""
                        flow.showsLinkPrompt = true
                    } label: {
                        Label("从网址安装…", systemImage: "link.badge.plus")
                    }
'''

PLUGIN_LINK_NEW = '''                    Button {
                        let clip = (Platform.pasteboardString ?? "")
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        #if os(iOS)
                        CompatURLPrompt.ask(title: "从网址安装插件", message: "输入 .codaplugin 文件的 https 地址",
                                            placeholder: "https://…/plugin.codaplugin",
                                            initial: CompatURLPrompt.firstURL(in: clip) ?? "",
                                            confirmTitle: "读取") { [flow] value in
                            guard let value else { return }
                            let address = value.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !address.isEmpty else { return }
                            flow.link = address
                            flow.importLink()
                        }
                        #else
                        flow.link = clip.hasPrefix("http") ? clip : ""
                        flow.showsLinkPrompt = true
                        #endif
                    } label: {
                        Label("从网址安装…", systemImage: "link.badge.plus")
                    }
'''

INDEX_OLD = '''                    Button {
                        let clip = (Platform.pasteboardString ?? "")
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        address = clip.hasPrefix("http") ? clip : ""
                        showsAdd = true
                    } label: {
                        Label("添加插件源…", systemImage: "plus")
                    }
'''

INDEX_NEW = '''                    Button {
                        let clip = (Platform.pasteboardString ?? "")
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        #if os(iOS)
                        CompatURLPrompt.ask(title: "添加插件源", message: "输入插件源 index.json 的 https 地址",
                                            placeholder: "https://…/index.json",
                                            initial: CompatURLPrompt.firstURL(in: clip) ?? "",
                                            confirmTitle: "添加") { value in
                            guard let value else { return }
                            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            isAdding = true
                            Task {
                                defer { isAdding = false }
                                do { try await manager.addIndex(trimmed) } catch { self.error = error.localizedDescription }
                            }
                        }
                        #else
                        address = clip.hasPrefix("http") ? clip : ""
                        showsAdd = true
                        #endif
                    } label: {
                        Label("添加插件源…", systemImage: "plus")
                    }
'''

SOURCE_OLD = '''            Button {
                let clip = (Platform.pasteboardString ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                presentation.link = clip.hasPrefix("http") ? clip : ""
                presentation.showsLinkPrompt = true
            } label: {
                actionLabel("在线导入", systemImage: "link.badge.plus")
            }
'''

SOURCE_NEW = '''            Button {
                let clip = (Platform.pasteboardString ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                #if os(iOS)
                CompatURLPrompt.ask(title: "在线导入", message: "输入音源脚本的下载地址",
                                    placeholder: "https://",
                                    initial: CompatURLPrompt.firstURL(in: clip) ?? "",
                                    confirmTitle: "导入") { [presentation] value in
                    guard let value else { return }
                    let address = value.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !address.isEmpty else { return }
                    presentation.link = address
                    presentation.importLink(presentation.link)
                }
                #else
                presentation.link = clip.hasPrefix("http") ? clip : ""
                presentation.showsLinkPrompt = true
                #endif
            } label: {
                actionLabel("在线导入", systemImage: "link.badge.plus")
            }
'''


def patch_file(path: pathlib.Path, old: str, new: str) -> None:
    text = path.read_text(encoding="utf-8")
    if new in text:
        print(f"already patched {path.relative_to(ROOT)}")
        return
    if text.count(old) != 1:
        raise SystemExit(f"anchor not found exactly once in {path.relative_to(ROOT)} "
                         "(run patch_ios15.py first, on a fresh upstream checkout)")
    path.write_text(text.replace(old, new), encoding="utf-8")
    print(f"patched {path.relative_to(ROOT)}")


helper = SRC / "Features" / "Shared" / "CompatURLPrompt.swift"
if helper.exists():
    print(f"already present {helper.relative_to(ROOT)}")
else:
    helper.write_text(HELPER, encoding="utf-8")
    print(f"added {helper.relative_to(ROOT)}")

patch_file(SRC / "Features/Pages/Plugins/PluginsView.swift", PLUGIN_LINK_OLD, PLUGIN_LINK_NEW)
patch_file(SRC / "Features/Pages/Plugins/PluginsView.swift", INDEX_OLD, INDEX_NEW)
patch_file(SRC / "Features/Pages/CustomSourcesSection.swift", SOURCE_OLD, SOURCE_NEW)

print("fix_url_prompt: done")
