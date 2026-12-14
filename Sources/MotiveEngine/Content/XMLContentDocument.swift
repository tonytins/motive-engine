import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

final class XMLContentElement {
    static let editorSchemaAttributes: Set<String> = [
        "xmlns:xsi",
        "xsi:noNamespaceSchemaLocation",
    ]

    let name: String
    let attributes: [String: String]
    private(set) var children: [XMLContentElement] = []
    private(set) var text = ""

    init(name: String, attributes: [String: String]) {
        self.name = name
        self.attributes = attributes
    }

    func validate(
        attributes allowedAttributes: Set<String>,
        children allowedChildren: Set<String>,
        allowsText: Bool = false
    ) throws {
        for attribute in attributes.keys where !allowedAttributes.contains(attribute) {
            throw XMLContentError.unexpectedAttribute(attribute, element: name)
        }
        for child in children where !allowedChildren.contains(child.name) {
            throw XMLContentError.unexpectedElement(child.name, parent: name)
        }
        guard allowsText || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw XMLContentError.unexpectedText(element: name)
        }
    }

    func requiredAttribute(_ attribute: String) throws -> String {
        guard let value = attributes[attribute] else {
            throw XMLContentError.missingAttribute(attribute, element: name)
        }
        return value
    }

    func optionalAttribute(_ attribute: String) -> String? {
        attributes[attribute]
    }

    func requiredChild(_ childName: String) throws -> XMLContentElement {
        let matches = children.filter { $0.name == childName }
        guard let child = matches.first else {
            throw XMLContentError.missingElement(childName, parent: name)
        }
        guard matches.count == 1 else {
            throw XMLContentError.duplicateElement(childName, parent: name)
        }
        return child
    }

    func optionalChild(_ childName: String) throws -> XMLContentElement? {
        let matches = children.filter { $0.name == childName }
        guard matches.count <= 1 else {
            throw XMLContentError.duplicateElement(childName, parent: name)
        }
        return matches.first
    }

    func childElements(named childName: String) -> [XMLContentElement] {
        children.filter { $0.name == childName }
    }

    func textValue() -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    fileprivate func append(_ child: XMLContentElement) {
        children.append(child)
    }

    fileprivate func append(text: String) {
        self.text += text
    }
}

enum XMLContentDocument {
    static func parse(_ data: Data) throws -> XMLContentElement {
        let builder = XMLContentTreeBuilder()
        let parser = XMLParser(data: data)
        parser.delegate = builder
        parser.shouldResolveExternalEntities = false

        guard parser.parse() else {
            if let error = builder.error ?? parser.parserError {
                throw error
            }
            throw XMLContentError.malformedDocument
        }
        guard let root = builder.root, builder.openElements.isEmpty else {
            throw XMLContentError.malformedDocument
        }
        return root
    }
}

private final class XMLContentTreeBuilder: NSObject, XMLParserDelegate {
    private(set) var root: XMLContentElement?
    private(set) var openElements: [XMLContentElement] = []
    private(set) var error: Error?

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        guard error == nil else {
            return
        }

        let element = XMLContentElement(name: elementName, attributes: attributeDict)
        if let parent = openElements.last {
            parent.append(element)
        } else if root == nil {
            root = element
        } else {
            fail(XMLContentError.malformedDocument, parser: parser)
            return
        }
        openElements.append(element)
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        guard error == nil else {
            return
        }
        guard let element = openElements.popLast(), element.name == elementName else {
            fail(XMLContentError.malformedDocument, parser: parser)
            return
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        openElements.last?.append(text: string)
    }

    func parser(
        _ parser: XMLParser,
        foundInternalEntityDeclarationWithName name: String,
        value: String?
    ) {
        fail(XMLContentError.entityDeclarationNotAllowed, parser: parser)
    }

    func parser(
        _ parser: XMLParser,
        foundExternalEntityDeclarationWithName name: String,
        publicID: String?,
        systemID: String?
    ) {
        fail(XMLContentError.entityDeclarationNotAllowed, parser: parser)
    }

    private func fail(_ error: Error, parser: XMLParser) {
        self.error = error
        parser.abortParsing()
    }
}

enum XMLContentError: Error, CustomStringConvertible {
    case malformedDocument
    case entityDeclarationNotAllowed
    case missingAttribute(String, element: String)
    case unexpectedAttribute(String, element: String)
    case missingElement(String, parent: String)
    case duplicateElement(String, parent: String)
    case unexpectedElement(String, parent: String)
    case unexpectedText(element: String)
    case invalidValue(String, element: String, attribute: String)
    case invalidTextValue(String, element: String)

    var description: String {
        switch self {
        case .malformedDocument:
            "The XML document is malformed."
        case .entityDeclarationNotAllowed:
            "XML entity declarations are not allowed."
        case let .missingAttribute(attribute, element):
            "Element '\(element)' is missing the '\(attribute)' attribute."
        case let .unexpectedAttribute(attribute, element):
            "Element '\(element)' has an unexpected '\(attribute)' attribute."
        case let .missingElement(child, parent):
            "Element '\(parent)' is missing the '\(child)' element."
        case let .duplicateElement(child, parent):
            "Element '\(parent)' has more than one '\(child)' element."
        case let .unexpectedElement(child, parent):
            "Element '\(parent)' has an unexpected '\(child)' child."
        case let .unexpectedText(element):
            "Element '\(element)' cannot contain text."
        case let .invalidValue(value, element, attribute):
            "Element '\(element)' has an invalid '\(attribute)' value '\(value)'."
        case let .invalidTextValue(value, element):
            "Element '\(element)' has invalid text '\(value)'."
        }
    }
}
