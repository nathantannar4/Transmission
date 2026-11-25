//
// Copyright (c) Nathan Tannar
//

#if os(iOS)

import SwiftUI
import Engine

@available(iOS 14.0, *)
@frozen
public struct MenuIdentifier: Hashable, ExpressibleByStringLiteral {

    public var id: UIMenu.Identifier

    @inlinable
    public init(stringLiteral value: StringLiteralType) {
        self.id = UIMenu.Identifier(value)
    }

    @inlinable
    public init(rawValue value: String) {
        self.id = UIMenu.Identifier(value)
    }

    @inlinable
    public init(id: UIMenu.Identifier) {
        self.id = id
    }

    public func toUIKit() -> UIMenu.Identifier {
        return id
    }
}

@available(iOS 14.0, *)
@frozen
public struct MenuOptions: OptionSet {
    public var rawValue: UInt
    public init(rawValue: UInt) {
        self.rawValue = rawValue
    }

    /// Show children inline in parent, instead of hierarchically
    public static let displayInline = MenuOptions(rawValue: 1 << 0)

    /// Indicates whether the menu should be rendered with a destructive appearance in its parent
    public static let destructive = MenuOptions(rawValue: 1 << 1)

    /// Indicates whether the menu (and any submenus) should only allow a single "on" menu item.
    @available(iOS 15.0, *)
    public static let singleSelection = MenuOptions(rawValue: 1 << 2)

    /// Indicates that this menu should be rendered as a palette.
    @available(iOS 17.0, *)
    public static let displayAsPalette = MenuOptions(rawValue: 1 << 3)

    public func toUIKit() -> UIMenu.Options {
        var options = UIMenu.Options()
        if contains(.displayInline) { options.insert(.displayInline) }
        if contains(.destructive) { options.insert(.destructive) }
        if #available(iOS 15.0, *) {
            if contains(.singleSelection) { options.insert(.singleSelection) }
        }
        if #available(iOS 17.0, *) {
            if contains(.displayAsPalette) { options.insert(.displayAsPalette) }
        }
        return options
    }
}

@available(iOS 14.0, *)
@frozen
public struct MenuDisplayPreferences {

    @usableFromInline
    var preferredLineLimit: Int?

    @available(iOS 17.4, *)
    public var lineLimit: Int? {
        get { preferredLineLimit }
        set { preferredLineLimit = newValue }
    }

    @inlinable
    public init(
        preferredLineLimit: Int? = nil
    ) {
        self.preferredLineLimit = preferredLineLimit
    }

    @available(iOS 17.4, *)
    @MainActor
    public func toUIKit() -> UIMenuDisplayPreferences {
        let preferences = UIMenuDisplayPreferences()
        if let lineLimit {
            preferences.maximumNumberOfTitleLines = lineLimit
        }
        return preferences
    }
}

@frozen
public struct MenuSize {
    @usableFromInline
    enum Value {
        case small
        case medium
        case large
        case automatic
    }
    @usableFromInline
    var value: Value

    @available(iOS 16.0, *)
    public static var small: MenuSize {
        MenuSize(value: .small)
    }

    @available(iOS 16.0, *)
    public static var medium: MenuSize {
        MenuSize(value: .medium)
    }

    @available(iOS 16.0, *)
    public static var large: MenuSize {
        MenuSize(value: .large)
    }

    /// Automatically determine the appropriate element size for the current context.
    public static var automatic: MenuSize {
        MenuSize(value: .automatic)
    }

    @available(iOS, deprecated: 16.0, renamed: "small")
    public static var prefersSmall: MenuSize {
        if #available(iOS 16.0, *) {
            return .small
        }
        return .automatic
    }

    @available(iOS, deprecated: 16.0, renamed: "medium")
    public static var prefersMedium: MenuSize {
        if #available(iOS 16.0, *) {
            return .medium
        }
        return .automatic
    }

    @available(iOS, deprecated: 16.0, renamed: "large")
    public static var prefersLarge: MenuSize {
        if #available(iOS 16.0, *) {
            return .large
        }
        return .automatic
    }

    @available(iOS 16.0, *)
    public func toUIKit() -> UIMenu.ElementSize {
        switch value {
        case .small:
            return .small
        case .medium:
            return .medium
        case .large:
            return .large
        case .automatic:
            if #available(iOS 17.0, *) {
                return .automatic
            }
            return .large
        }
    }
}

@frozen
@available(iOS 14.0, *)
public struct MenuGroup<
    Header: View,
    Content: MenuElement,
    Footer: MenuElement
>: MenuElementRepresentable {

    public typealias ID = MenuIdentifier

    public var label: LabelElement
    public var id: ID?
    public var options: MenuOptions
    public var size: MenuSize
    public var displayPreferences: MenuDisplayPreferences
    public var layoutProperties: MenuElementLayoutProperties
    public var header: Header
    public var content: Content
    public var footer: Footer

    @usableFromInline
    init(
        id: ID?,
        options: MenuOptions,
        size: MenuSize,
        displayPreferences: MenuDisplayPreferences,
        order: MenuElementsOrder,
        preferredAlignment: Alignment?,
        label: LabelElement,
        header: Header,
        content: Content,
        footer: Footer
    ) {
        self.label = label
        self.id = id
        self.options = options
        self.size = size
        self.displayPreferences = displayPreferences
        self.layoutProperties = MenuElementLayoutProperties(
            order: order,
            preferredAlignment: preferredAlignment
        )
        self.header = header
        self.content = content
        self.footer = footer
    }

    // MARK: Label

    @inlinable
    public init(
        id: ID? = nil,
        options: MenuOptions = [],
        size: MenuSize = .automatic,
        displayPreferences: MenuDisplayPreferences = MenuDisplayPreferences(),
        order: MenuElementsOrder = .automatic,
        preferredAlignment: Alignment? = nil,
        @MenuBuilder content: () -> Content,
        @LabelElementBuilder label: () -> LabelElement
    ) where Header == EmptyView, Footer == EmptyMenuElement {
        self.init(
            id: id,
            options: options,
            size: size,
            displayPreferences: displayPreferences,
            order: order,
            preferredAlignment: preferredAlignment,
            label: label(),
            header: EmptyView(),
            content: content(),
            footer: EmptyMenuElement()
        )
    }

    @available(iOS 16.0, *)
    @inlinable
    public init(
        id: ID? = nil,
        options: MenuOptions = [],
        size: MenuSize = .automatic,
        displayPreferences: MenuDisplayPreferences = MenuDisplayPreferences(),
        order: MenuElementsOrder = .automatic,
        preferredAlignment: Alignment? = nil,
        @MenuBuilder content: () -> Content,
        @LabelElementBuilder label: () -> LabelElement,
        @ViewBuilder header: () -> Header
    ) where Footer == EmptyMenuElement {
        self.init(
            id: id,
            options: options,
            size: size,
            displayPreferences: displayPreferences,
            order: order,
            preferredAlignment: preferredAlignment,
            label: label(),
            header: header(),
            content: content(),
            footer: EmptyMenuElement()
        )
    }

    @available(iOS 26.0, *)
    @inlinable
    public init(
        id: ID? = nil,
        options: MenuOptions = [],
        size: MenuSize = .automatic,
        displayPreferences: MenuDisplayPreferences = MenuDisplayPreferences(),
        order: MenuElementsOrder = .automatic,
        preferredAlignment: Alignment? = nil,
        @MenuBuilder content: () -> Content,
        @LabelElementBuilder label: () -> LabelElement,
        @MenuBuilder footer: () -> Footer
    ) where Header == EmptyView {
        self.init(
            id: id,
            options: options,
            size: size,
            displayPreferences: displayPreferences,
            order: order,
            preferredAlignment: preferredAlignment,
            label: label(),
            header: EmptyView(),
            content: content(),
            footer: footer()
        )
    }

    @available(iOS 26.0, *)
    @inlinable
    public init(
        id: ID? = nil,
        options: MenuOptions = [],
        size: MenuSize = .automatic,
        displayPreferences: MenuDisplayPreferences = MenuDisplayPreferences(),
        order: MenuElementsOrder = .automatic,
        preferredAlignment: Alignment? = nil,
        @MenuBuilder content: () -> Content,
        @LabelElementBuilder label: () -> LabelElement,
        @ViewBuilder header: () -> Header,
        @MenuBuilder footer: () -> Footer
    ) {
        self.init(
            id: id,
            options: options,
            size: size,
            displayPreferences: displayPreferences,
            order: order,
            preferredAlignment: preferredAlignment,
            label: label(),
            header: header(),
            content: content(),
            footer: footer()
        )
    }

    // MARK: Inline

    @inlinable
    public init(
        id: ID? = nil,
        options: MenuOptions = [.displayInline],
        size: MenuSize = .automatic,
        displayPreferences: MenuDisplayPreferences = MenuDisplayPreferences(),
        order: MenuElementsOrder = .automatic,
        preferredAlignment: Alignment? = nil,
        @MenuBuilder content: () -> Content
    ) where Header == EmptyView, Footer == EmptyMenuElement {
        self.init(
            id: id,
            options: options,
            size: size,
            displayPreferences: displayPreferences,
            order: order,
            preferredAlignment: preferredAlignment,
            label: LabelElement(),
            header: EmptyView(),
            content: content(),
            footer: EmptyMenuElement()
        )
    }

    @available(iOS 16.0, *)
    @inlinable
    public init(
        id: ID? = nil,
        options: MenuOptions = [.displayInline],
        size: MenuSize = .automatic,
        displayPreferences: MenuDisplayPreferences = MenuDisplayPreferences(),
        order: MenuElementsOrder = .automatic,
        preferredAlignment: Alignment? = nil,
        @MenuBuilder content: () -> Content,
        @ViewBuilder header: () -> Header
    ) where Footer == EmptyMenuElement {
        self.init(
            id: id,
            options: options,
            size: size,
            displayPreferences: displayPreferences,
            order: order,
            preferredAlignment: preferredAlignment,
            label: LabelElement(),
            header: header(),
            content: content(),
            footer: EmptyMenuElement()
        )
    }

    @available(iOS 26.0, *)
    @inlinable
    public init(
        id: ID? = nil,
        options: MenuOptions = [.displayInline],
        size: MenuSize = .automatic,
        displayPreferences: MenuDisplayPreferences = MenuDisplayPreferences(),
        order: MenuElementsOrder = .automatic,
        preferredAlignment: Alignment? = nil,
        @MenuBuilder content: () -> Content,
        @MenuBuilder footer: () -> Footer
    ) where Header == EmptyView {
        self.init(
            id: id,
            options: options,
            size: size,
            displayPreferences: displayPreferences,
            order: order,
            preferredAlignment: preferredAlignment,
            label: LabelElement(),
            header: EmptyView(),
            content: content(),
            footer: footer()
        )
    }

    @available(iOS 26.0, *)
    @inlinable
    public init(
        id: ID? = nil,
        options: MenuOptions = [.displayInline],
        size: MenuSize = .automatic,
        displayPreferences: MenuDisplayPreferences = MenuDisplayPreferences(),
        order: MenuElementsOrder = .automatic,
        preferredAlignment: Alignment? = nil,
        @MenuBuilder content: () -> Content,
        @ViewBuilder header: () -> Header,
        @MenuBuilder footer: () -> Footer
    ) {
        self.init(
            id: id,
            options: options,
            size: size,
            displayPreferences: displayPreferences,
            order: order,
            preferredAlignment: preferredAlignment,
            label: LabelElement(),
            header: header(),
            content: content(),
            footer: footer()
        )
    }

    public typealias Menu = MenuBuilderMenu<Self>

    public func makeUIMenuElement(context: Context) -> Menu {
        let children = content._makeUIMenuElements(context: context)
        let menu: Menu
        if #available(iOS 16.0, *) {
            menu = Menu(
                title: label.title?.resolve(in: context.environment) ?? "",
                subtitle: label.subtitle?.resolve(in: context.environment),
                image: label.image?.toUIImage(in: context.environment),
                identifier: id?.toUIKit(),
                options: options.toUIKit(),
                preferredElementSize: size.toUIKit(),
                children: children
            )
        } else if #available(iOS 15.0, *) {
            menu = Menu(
                title: label.title?.resolve(in: context.environment) ?? "",
                subtitle: label.subtitle?.resolve(in: context.environment),
                image: label.image?.toUIImage(in: context.environment),
                identifier: id?.toUIKit(),
                options: options.toUIKit(),
                children: children
            )
        } else {
            menu = Menu(
                title: label.title?.resolve(in: context.environment) ?? "",
                image: label.image?.toUIImage(in: context.environment),
                identifier: id?.toUIKit(),
                options: options.toUIKit(),
                children: children
            )
        }
        if #available(iOS 17.4, *) {
            menu.displayPreferences = displayPreferences.toUIKit()
        }
        if #available(iOS 16.0, *) {
            updateHeaderView(menu)
        }
        if #available(iOS 26.0, *) {
            updateFooterElement(menu, context: context)
        }
        return menu
    }

    public func updateUIMenuElement(_ element: inout Menu, context: Context) {
        if let id {
            element.setValue(id.toUIKit(), forKey: "identifier")
        }
        element.setValue(label.title?.resolve(in: context.environment) ?? "", forKey: "title")
        if #available(iOS 15.0, *) {
            element.setValue(label.subtitle?.resolve(in: context.environment), forKey: "subtitle")
        }
        element.setValue(label.image?.toUIImage(in: context.environment), forKey: "image")
        element.setValue(options.toUIKit().rawValue, forKey: "options")
        if #available(iOS 16.0, *) {
            element.setValue(size.toUIKit().rawValue, forKey: "preferredElementSize")
        }
        if #available(iOS 17.4, *) {
            element.displayPreferences = displayPreferences.toUIKit()
        }

        var updated = element.children
        content._updateUIMenuElements(&updated, context: context)
        element = element.replacingChildren(updated) as! Menu

        if #available(iOS 16.0, *) {
            updateHeaderView(element)
        }
        if #available(iOS 26.0, *) {
            updateFooterElement(element, context: context)
        }
    }

    @available(iOS 16.0, *)
    private func updateHeaderView(_ menu: Menu) {
        if header.isEmptyView {
            menu.headerView = nil
        } else if let hostingView = menu.headerView as? HostingView<MenuElementViewBody<Header>> {
            hostingView.content.content = header
        } else {
            menu.headerView = UIMenu.headerView(content: header)
        }
    }

    @available(iOS 26.0, *)
    private func updateFooterElement(_ menu: Menu, context: Context) {
        if footer._makeMenuElementsCount() != 1 {
            menu.pinnedFooterElement = nil
        } else if var element = menu.pinnedFooterElement {
            footer._updateUIMenuElement(&element, context: context)
            menu.pinnedFooterElement = element
        } else {
            menu.pinnedFooterElement = footer._makeUIMenuElement(context: context)
        }
    }

    public func _makeMenuElementsCount() -> Int {
        if options.contains(.displayInline) {
            return content._makeMenuElementsCount()
        }
        return 1
    }

    public func _updateVisibleUIMenu(_ menu: inout UIMenu, context: Context, stop: inout Bool) {
        if var updated = menu as? Menu, menu.identifier.rawValue.hasPrefix("com.apple.menu.dynamic") || id?.toUIKit() == menu.identifier {
            updateUIMenuElement(&updated, context: context)
            menu = updated
            stop = true
        } else {
            content._updateVisibleUIMenu(&menu, context: context, stop: &stop)
        }
    }
}

// MARK: - Previews

@available(iOS 14.0, *)
struct MenuGroup_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Preview()
        }
    }

    struct Preview: View {
        @State var isLarge = false

        @MenuBuilder
        var options: some MenuElement {
            MenuButton(isSelected: !isLarge) {
                withAnimation {
                    isLarge = false
                }
            } label: {
                Image(systemName: "textformat.size.smaller")
                Text("Small")
            }

            MenuButton(isSelected: isLarge) {
                withAnimation {
                    isLarge = true
                }
            } label: {
                Image(systemName: "textformat.size.larger")
                Text("Large")
            }
        }

        var body: some View {
            VStack {
                MenuSourceViewLink {
                    MenuGroup(options: .displayInline, size: .prefersSmall) {
                        options
                    } label: {
                        Text("Options")
                    }

                    MenuGroup(options: .displayInline, size: .prefersMedium) {
                        options
                    } label: {
                        Text("Options")
                    }

                    MenuGroup(options: .displayInline, size: .prefersLarge) {
                        options
                    } label: {
                        Text("Options")
                    }

                    MenuGroup {
                        MenuButton {

                        } label: {
                            Text("Lorem ipsum dolor sit amet consectetur adipiscing elit. Quisque faucibus ex sapien vitae pellentesque sem placerat.")
                        }
                    }

                    MenuGroup {
                        MenuButton {

                        } label: {
                            Text("Action")
                        }
                    } label: {
                        Image(systemName: "character.text.justify")
                        Text("More")
                    }
                } label: {
                    Text("Menu")
                }

                if #available(iOS 16.0, *) {
                    MenuSourceViewLink {
                        MenuGroup {
                            MenuButton {

                            } label: {
                                Text("Action")
                            }
                        } header: {
                            HStack {
                                Circle()
                                    .fill(Color.blue)
                                    .frame(width: 20, height: 20)

                                Text("Header")
                            }
                        }
                    } label: {
                        Text("Header Menu")
                    }
                }

                if #available(iOS 26.0, *) {
                    MenuSourceViewLink {
                        MenuGroup {
                            MenuButton {

                            } label: {
                                Text("Action")
                            }
                        } header: {
                            HStack {
                                Circle()
                                    .fill(Color.blue)
                                    .frame(width: 20, height: 20)

                                Text("Header")
                            }
                        } footer: {
                            MenuButton {

                            } label: {
                                Text("Footer Action")
                            }
                        }
                    } label: {
                        Text("Header/Footer Menu")
                    }
                }
            }
        }
    }
}

#endif
