# XML Content and DocC Design

## Intent

Replace Motive Engine's mod-facing JSON documents with XML parsed using
FoundationXML, and publish its Swift API documentation through GitHub Pages.
The goal is a single, extensible content format for games and modders, with
editor-visible XML schemas and no new runtime dependency.

## Goals

- Read pack manifests, item definitions, lot layouts, and SWAF catalogs from
  XML.
- Keep current content meaning, defaults, validation, load order, and script
  behavior.
- Ship XML examples and schemas alongside the modding guide.
- Add `swift-docc-plugin` and a documentation workflow based on swift-cst's
  `.github/workflows/docs.yml`.

## Non-goals

- Keep reading or writing JSON mod content, or add a JSON-to-XML converter.
- Change the VM's internal JSON representation of Robusta instructions.
- Add XML writing APIs, a packed mod format, or new simulation behavior.

## Approaches

1. **XML as the sole content format (selected).** Replace all four
   mod-facing inputs, examples, schemas, and docs together. This gives
   modders one consistent format and avoids maintaining unused compatibility
   paths.
2. **Convert only pack manifests and items.** This leaves lot layouts and
   SWAF catalogs on JSON, splitting authoring conventions without a clear
   benefit.
3. **Read both XML and JSON.** This eases migration for existing users, but
   preserves two parsers and format contracts despite there being no known
   consumers.

## Format and API

- Use `pack.xml`, `items.xml`, `lot.xml`, and `swaf.xml`.
- Use one descriptive root element per document. Put simple scalar fields in
  attributes, repeated values in child elements, and motive rates/levels in
  named child elements with numeric values. Model SWAF's mutually exclusive
  triggers as distinct child elements.
- Parse with FoundationXML's `XMLParser`; do not add an XML-Codable package.
  Reject malformed structure and unknown required values. Do not resolve
  external entities. Preserve the existing semantic validation and
  pack-file-specific error paths.
- Replace public `jsonData` initializers with `xmlData` initializers. Keep
  the pack's supported version at 1: the XML representation is the first
  supported pack format for this pre-alpha project, and no existing users
  or content need a migration path. This is a source and content format
  change; call it out in the release/task summary.
- Replace JSON Schemas with XML Schema documents under `schema/` so editors
  can validate authoring files. Tests must parse every shipped XML example
  through the production loader; the XSDs are authoring aids, not runtime
  validators.

## DocC

- Add swift-docc-plugin from `https://github.com/swiftlang/swift-docc-plugin`,
  starting at version `1.5.0` as swift-cst does. No target imports the plugin.
- Add `.github/workflows/docs.yml` based on swift-cst's workflow, adapted to
  this repository and its `MotiveEngine` and `MotiveEngineSWAF` library
  targets. Build on pull requests and publish to GitHub Pages on pushes to
  `main`; leave the Swift build/test workflow unchanged.
- Keep the documentation build focused on existing public API documentation;
  no broad API-writing project is part of this change.

## Constraints and compatibility

The package remains Swift-only, dependency-light, and cross-platform. The
new parser must not resolve external entities or turn malformed mod input
into a trap. JSON files and JSON-specific examples are removed only from
mod-facing formats; VM IR remains unchanged. Because no published mod
content is known to exist, the new XML format starts at pack format version
1 rather than adding a permanent legacy reader.

## Calls left to the builder

Choose a clear, regular XML element/attribute layout for each document and
implement strict parsing with FoundationXML. Keep duplicate detection,
optional defaults, and existing domain validation in force. Adapt the
upstream DocC workflow without copying its SwiftCST-specific target names or
URLs.
