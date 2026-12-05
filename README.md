# TMarkdownView (VCL & FireMonkey)

[English](README.md) | [Русский](README.ru.md)

A lightweight, fast, native Markdown rendering component for Delphi (**Delphi 7** up to **Delphi 13**, **VCL** and **FireMonkey**) designed to display Markdown documents without relying on heavy external browser engines (such as WebView2 or CEF).

Built on top of the modernized native [TRichView](https://github.com/bitmakerneo/TRichView) core (**v1.1.0+**) and includes [sgmVersions](https://github.com/bitmakerneo/sgmVersions).

![TMarkdownView Demo](docs/preview.jpg)

## Features

* **Cross-Platform VCL & FireMonkey Support:**
  * `TMarkdownView` (`src/MarkdownView.pas`) — native VCL control for **Delphi 7 – Delphi 13** (Win32 / Win64).
  * `TMarkdownViewFMX` (`src/MarkdownViewFMX.pas`) — native cross-platform FireMonkey control for **Windows, macOS, Linux, Android, and iOS**.
  * `MarkdownParserEngine` (`src/MarkdownParserEngine.pas`) — shared platform-independent Markdown parser core.
* **Headings & Checkpoints (Slugs):** Supports heading levels `#`-`######` with automatic checkpoint generation for internal anchor navigation.
* **Inline Formatting:** Bold, italic, bold italic, strikethrough, inline code, and proper handling of backslash-escaped characters (`\`).
* **Links & Callbacks:** Supports named links (`[text](url)`), auto-links (URLs), internal `#anchor` links, and the `OnLinkClick` event to intercept navigation.
* **Lists:** Ordered (`1.`) and unordered (`-`, `*`, `+`) lists with multi-level nesting support.
* **GFM Tables:** Supports GitHub Flavored Markdown tables (`| col1 | col2 |`) with column alignment (`:---`, `:---:`, `---:`), inline cell styling, selection/clipboard copy, and HTML table export.
* **Block Elements & Images:** Blockquotes (`>`), horizontal rules (`---`, `***`), fenced code blocks preserving original formatting and indentation, and local image rendering (`![alt](path)` including JPEG in Delphi 7 and cross-platform `TBitmap` in FMX).
* **Paragraphs, Streams, HTML Export & Print Preview:** Smart paragraph line joining, direct loading from files or `UTF-8` streams (`LoadFromStream`), built-in HTML export (`SaveHTML`), and A4 Print Preview (`TRVPrint` / `TRVPrintFMX`).

## Related Projects

* **[TRichView Modernized Core](https://github.com/bitmakerneo/TRichView)** - Cross-platform native VCL & FireMonkey rendering, table, and printing engine (**v1.1.0+**) used as the foundation for `TMarkdownView`.
* **[MarkdownView TC Plugin](https://github.com/bitmakerneo/MarkdownViewTCPlugin)** - Fast native Lister plugin (`wlx` / `wlx64`) for **Total Commander** (`F3` / `Ctrl+Q`) powered by `TMarkdownView`.
* **[sgmVersions](https://github.com/bitmakerneo/sgmVersions)** - Cross-version compiler directives include file (`Delphi 2` - `Delphi 13`).

## Project Structure

* `src/` - Shared parser core (`MarkdownParserEngine.pas`), VCL (`MarkdownView.pas`), and FireMonkey (`MarkdownViewFMX.pas`) components.
* `pkg/` & `pkg.fmx/` - Component packages for IDE installation (`MarkdownView_D7`, `MarkdownView_D13`, and `MarkdownViewFMX_D13`).
* `demo/` & `demo.fmx/` - VCL and FireMonkey sample applications showcasing live Markdown rendering, link navigation, HTML export, and A4 Print Preview.
* `test/` & `test.fmx/` - Unit test suites: **DUnit** for VCL (`MarkdownViewTests.dpr` - 11 tests) and **DUnitX** for FMX (`MarkdownViewFMXTests.dpr` - 8 tests).
* `bin/`, `dcu/` & `dcu.fmx/` - Output directories for compiled binaries and intermediate units.

## Quick Start

### IDE Installation
1. Ensure [TRichView](https://github.com/bitmakerneo/TRichView) (**v1.1.0+**) is installed or added to your Delphi Search Path (`sgmVersions.inc` is already included in `src/`).
2. Open the package matching your framework and IDE version:
   * **VCL (Delphi 7):** `pkg/MarkdownView_D7.dpk`
   * **VCL (Delphi 13):** `pkg/MarkdownView_D13.dproj`
   * **FireMonkey (Delphi 13):** `pkg.fmx/MarkdownViewFMX_D13.dproj`
3. Right-click the package in the Project Manager and choose **Compile**, then **Install**.
4. Drop `TMarkdownView` (VCL) or `TMarkdownViewFMX` (FireMonkey) onto your form from the Tool Palette (make sure `src/` is added to your Delphi Library Path).

### Basic Usage

```delphi
uses
  MarkdownView; // or MarkdownViewFMX for FireMonkey

procedure TForm1.LoadDocument;
var
  LStream: TFileStream;
begin
  // Load directly from a file
  MarkdownView1.LoadFromFile('README.md');

  // Or load from a UTF-8 stream
  LStream := TFileStream.Create('README.md', fmOpenRead or fmShareDenyWrite);
  try
    MarkdownView1.LoadFromStream(LStream);
  finally
    LStream.Free;
  end;

  // Or assign Markdown text / TStrings directly
  // MarkdownView1.MarkdownText := '# Hello, World!' + sLineBreak + 'Text with **bold** styling.';
  // MarkdownView1.MarkdownLines := Memo1.Lines;
end;
```

### Handling Link Clicks

```delphi
procedure TForm1.MarkdownView1LinkClick(const aSender: TObject; const aUrl: string);
begin
  // Handle internal anchor links (#section) or open external URLs in the browser
end;
```

## Testing

* **VCL (DUnit):** Open `test/MarkdownViewTests.dpr` (or `pgMain.groupproj`), build, and run `MarkdownViewTests.exe` (**11 test cases**).
* **FireMonkey (DUnitX):** Open `test.fmx/MarkdownViewFMXTests.dpr` (or `pgMainFMX.groupproj`), build, and run `MarkdownViewFMXTests.exe` (**8 test cases**).

## License

Distributed under the MIT License. See `LICENSE` for more information.