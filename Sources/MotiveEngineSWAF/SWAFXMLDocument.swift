import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

final class SWAFXMLElement {
    let name: String
    let attributes: [String: String]
    private(set) var children: [SWAFXMLElement] = []
    private(set) var text = ""

    init(name: String, attributes: [String: String]) {
        self.name = name
        self.attributes = attributes
    }

    func validate(
        attributes allowedAttributes: Set<String>,
        children allowedChildren: Set<String>
    ) throws {
        for attribute in attributes.keys where !allowedAttributes.contains(attribute) {
            throw SWAFXMLError.unexpectedAttribute(attribute, element: name)
        }
        for child in children where !allowedChildren.contains(child.name) {
            throw SWAFXMLError.unexpectedElement(child.name, parent: name)
        }
        guard text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SWAFXMLError.unexpectedText(name)
        }
    }

    func requiredAttribute(_ attribute: String) throws -> String {
        guard let value = attributes[attribute] else {
            throw SWAFXMLError.missingAttribute(attribute, element: name)
        }
        return value
    }

    func optionalAttribute(_ attribute: String) -> String? {
        attributes[attribute]
    }

    func requiredChild(_ childName: String) throws -> SWAFXMLElement {
        let matches = children.filter { $0.name == childName }
        guard let child = matches.first else {
            throw SWAFXMLError.missingElement(childName, parent: name)
        }
        guard matches.count == 1 else {
            throw SWAFXMLError.duplicateElement(childName, parent: name)
        }
        return child
    }

    func optionalChild(_ childName: String) throws -> SWAFXMLElement? {
        let matches = children.filter { $0.name == childName }
        guard matches.count <= 1 else {
            throw SWAFXMLError.duplicateElement(childName, parent: name)
        }
        return matches.first
    }

    func childElements(named childName: String) -> [SWAFXMLElement] {
        children.filter { $0.name == childName }
    }

    fileprivate func append(_ child: SWAFXMLElement) {
        children.append(child)
    }

    fileprivate func append(text: String) {
        self.text += text
    }
}

enum SWAFXMLDocument {
    static let editorSchemaAttributes: Set<String> = [
        "xmlns:xsi",
        "xsi:noNamespaceSchemaLocation",
    ]

    static func parse(_ data: Data) throws -> SWAFXMLElement {
        let builder = SWAFXMLTreeBuilder()
        let parser = XMLParser(data: data)
        parser.delegate = builder
        parser.shouldResolveExternalEntities = false

        guard parser.parse() else {
            if let error = builder.error ?? parser.parserError {
                throw error
            }
            throw SWAFXMLError.malformedDocument
        }
        guard let root = builder.root, builder.openElements.isEmpty else {
            throw SWAFXMLError.malformedDocument
        }
        return root
    }
}

private final class SWAFXMLTreeBuilder: NSObject, XMLParserDelegate {
    private(set) var root: SWAFXMLElement?
    private(set) var openElements: [SWAFXMLElement] = []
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

        let element = SWAFXMLElement(name: elementName, attributes: attributeDict)
        if let parent = openElements.last {
            parent.append(element)
        } else if root == nil {
            root = element
        } else {
            fail(SWAFXMLError.malformedDocument, parser: parser)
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
            fail(SWAFXMLError.malformedDocument, parser: parser)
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
        fail(SWAFXMLError.entityDeclarationNotAllowed, parser: parser)
    }

    func parser(
        _ parser: XMLParser,
        foundExternalEntityDeclarationWithName name: String,
        publicID: String?,
        systemID: String?
    ) {
        fail(SWAFXMLError.entityDeclarationNotAllowed, parser: parser)
    }

    private func fail(_ error: Error, parser: XMLParser) {
        self.error = error
        parser.abortParsing()
    }
}

enum SWAFXMLError: Error, CustomStringConvertible {
    case malformedDocument
    case entityDeclarationNotAllowed
    case missingAttribute(String, element: String)
    case unexpectedAttribute(String, element: String)
    case missingElement(String, parent: String)
    case duplicateElement(String, parent: String)
    case unexpectedElement(String, parent: String)
    case unexpectedText(String)
    case invalidValue(String, element: String, attribute: String)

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
        }
    }
}
