unit uTestMarkdownView;

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms,
  TestFramework, RichViewCore, MarkdownView;

type
  TTestMarkdownView = class(TTestCase)
  private
    fForm: TForm;
    fMarkdownView: TMarkdownView;
    fClickedUrl: string;
    procedure OnTestLinkClick(const aSender: TObject; const aUrl: string);
    function ItemText(const aIndex: Integer): string;
    function ItemStyle(const aIndex: Integer): Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestHeadingsAndSlugs;
    procedure TestInlineFormatting;
    procedure TestEscapedCharacters;
    procedure TestNamedLinksAndCallback;
    procedure TestAutoLinks;
    procedure TestListsUnorderedAndOrdered;
    procedure TestBlockquoteAndHorizontalRule;
    procedure TestCodeBlockPreservesFormatting;
    procedure TestParagraphLineJoining;
    procedure TestLoadFromUTF8Stream;
    procedure TestGFMTables;
  end;

implementation

uses
  MarkdownParserEngine;

{ TTestMarkdownView }

procedure TTestMarkdownView.SetUp;
begin
  fForm := TForm.Create(nil);
  fForm.Width := 600;
  fForm.Height := 400;
  fMarkdownView := TMarkdownView.Create(fForm);
  fMarkdownView.Parent := fForm;
  fMarkdownView.Width := 560;
  fMarkdownView.Height := 360;
  fMarkdownView.OnLinkClick := OnTestLinkClick;
  fClickedUrl := '';
end;

procedure TTestMarkdownView.TearDown;
begin
  fForm.Free;
end;

procedure TTestMarkdownView.OnTestLinkClick(const aSender: TObject; const aUrl: string);
begin
  fClickedUrl := aUrl;
end;

function TTestMarkdownView.ItemText(const aIndex: Integer): string;
begin
  Result := fMarkdownView.Engine.Items[aIndex].Text;
end;

function TTestMarkdownView.ItemStyle(const aIndex: Integer): Integer;
begin
  Result := fMarkdownView.Engine.Items[aIndex].StyleNo;
end;

procedure TTestMarkdownView.TestHeadingsAndSlugs;
begin
  fMarkdownView.MarkdownText :=
    '# Main Title'#13#10 +
    '## Sub Section 2'#13#10 +
    '###### Tiny Header';

  // Каждый заголовок создаёт CheckPoint + текстовый элемент (итого 6 элементов)
  CheckEquals(6, fMarkdownView.LineCount);
  CheckEquals(rvsCheckPoint, ItemStyle(0));
  CheckEquals('main-title', ItemText(0));
  CheckEquals(fMarkdownView.GetStyleIndex(mskH1), ItemStyle(1));
  CheckEquals('Main Title', ItemText(1));

  CheckEquals('sub-section-2', ItemText(2));
  CheckEquals(fMarkdownView.GetStyleIndex(mskH2), ItemStyle(3));

  CheckEquals(fMarkdownView.GetStyleIndex(mskH6), ItemStyle(5));
end;

procedure TTestMarkdownView.TestInlineFormatting;
begin
  fMarkdownView.MarkdownText := 'Normal **bold** *italic* ***both*** ~~strike~~ `code`';

  CheckEquals(10, fMarkdownView.LineCount);
  CheckEquals('Normal ', ItemText(0));
  CheckEquals(fMarkdownView.GetStyleIndex(mskNormal), ItemStyle(0));

  CheckEquals('bold', ItemText(1));
  CheckEquals(fMarkdownView.GetStyleIndex(mskBold), ItemStyle(1));

  CheckEquals('italic', ItemText(3));
  CheckEquals(fMarkdownView.GetStyleIndex(mskItalic), ItemStyle(3));

  CheckEquals('both', ItemText(5));
  CheckEquals(fMarkdownView.GetStyleIndex(mskBoldItalic), ItemStyle(5));

  CheckEquals('strike', ItemText(7));
  CheckEquals(fMarkdownView.GetStyleIndex(mskStrikeOut), ItemStyle(7));

  CheckEquals('code', ItemText(9));
  CheckEquals(fMarkdownView.GetStyleIndex(mskInlineCode), ItemStyle(9));
end;

procedure TTestMarkdownView.TestEscapedCharacters;
begin
  fMarkdownView.MarkdownText := '\*literal\* and \`not code\`';
  CheckEquals(1, fMarkdownView.LineCount);
  CheckEquals('*literal* and `not code`', ItemText(0));
  CheckEquals(fMarkdownView.GetStyleIndex(mskNormal), ItemStyle(0));
end;

procedure TTestMarkdownView.TestNamedLinksAndCallback;
begin
  fMarkdownView.MarkdownText := 'Visit [StudioGM](https://studiogm.us) now.';

  CheckEquals(3, fMarkdownView.LineCount);
  CheckEquals(1, fMarkdownView.Links.Count);
  CheckEquals('https://studiogm.us', fMarkdownView.GetLinkURL(0));
  CheckEquals('StudioGM', ItemText(1));
  CheckEquals(fMarkdownView.GetStyleIndex(mskLink), ItemStyle(1));

  // Симулируем клик по ссылке ID = 0
  if Assigned(fMarkdownView.OnJump) then
    fMarkdownView.OnJump(fMarkdownView, 0);
  CheckEquals('https://studiogm.us', fClickedUrl);
end;

procedure TTestMarkdownView.TestAutoLinks;
begin
  fMarkdownView.MarkdownText := 'Check (https://example.com).';

  CheckEquals(3, fMarkdownView.LineCount);
  CheckEquals(1, fMarkdownView.Links.Count);
  CheckEquals('https://example.com', fMarkdownView.GetLinkURL(0));
  CheckEquals('Check (', ItemText(0));
  CheckEquals('https://example.com', ItemText(1));
  CheckEquals(fMarkdownView.GetStyleIndex(mskLink), ItemStyle(1));
  CheckEquals(').', ItemText(2));
end;

procedure TTestMarkdownView.TestListsUnorderedAndOrdered;
begin
  fMarkdownView.MarkdownText :=
    '- Item A'#13#10 +
    '  - Nested B'#13#10 +
    '1. First'#13#10 +
    '2. Second';

  // Каждый пункт списка: маркер + текст = 8 элементов
  CheckEquals(8, fMarkdownView.LineCount);
  CheckEquals(fMarkdownView.GetStyleIndex(mskListMarker), ItemStyle(0));
  CheckEquals('Item A', ItemText(1));
  CheckEquals('Nested B', ItemText(3));
  CheckEquals('1. ', TrimLeft(ItemText(4)));
  CheckEquals('First', ItemText(5));
end;

procedure TTestMarkdownView.TestBlockquoteAndHorizontalRule;
begin
  fMarkdownView.MarkdownText :=
    '> Quote text'#13#10 +
    '---';

  CheckEquals(3, fMarkdownView.LineCount);
  CheckEquals(fMarkdownView.GetStyleIndex(mskBlockquote), ItemStyle(1));
  CheckEquals('Quote text', ItemText(1));
  CheckEquals(rvsBreak, ItemStyle(2));
end;

procedure TTestMarkdownView.TestCodeBlockPreservesFormatting;
begin
  fMarkdownView.MarkdownText :=
    '```pascal'#13#10 +
    '  x := **not_bold**;'#13#10 +
    '```';

  // Строка кода + пустая строка после блока
  CheckEquals(2, fMarkdownView.LineCount);
  CheckEquals(fMarkdownView.GetStyleIndex(mskCodeBlock), ItemStyle(0));
  CheckEquals('      x := **not_bold**;', ItemText(0));
end;

procedure TTestMarkdownView.TestParagraphLineJoining;
begin
  fMarkdownView.MarkdownText :=
    'First line'#13#10 +
    'second line'#13#10 +
    ''#13#10 +
    'New paragraph';

  // 1-й абзац (склеенный), пустая строка, 2-й абзац = 3 элемента
  CheckEquals(3, fMarkdownView.LineCount);
  CheckEquals('First line second line', ItemText(0));
  CheckEquals('', ItemText(1));
  CheckEquals('New paragraph', ItemText(2));
end;

procedure TTestMarkdownView.TestLoadFromUTF8Stream;
var
  MS: TMemoryStream;
  UTF8Payload: AnsiString;
begin
  // UTF-8 BOM + "# Привет" (#D0#9F#D1#80#D0#B8#D0#B2#D0#B5#D1#82)
  UTF8Payload := #$EF#$BB#$BF + '# ' + #$D0#$9F#$D1#$80#$D0#$B8#$D0#$B2#$D0#$B5#$D1#$82;

  MS := TMemoryStream.Create;
  try
    MS.WriteBuffer(Pointer(UTF8Payload)^, Length(UTF8Payload));
    MS.Position := 0;
    fMarkdownView.LoadFromStream(MS);

    CheckEquals(2, fMarkdownView.LineCount);
    CheckEquals('Привет', ItemText(1));
  finally
    MS.Free;
  end;
end;

procedure TTestMarkdownView.TestGFMTables;
var
  lTable: TRVTableItem;
begin
  fMarkdownView.MarkdownText :=
    '| Left | Center | Right |'#13#10 +
    '| :--- | :---: | ---: |'#13#10 +
    '| `code` | **bold** | a \| b |';

  CheckEquals(1, fMarkdownView.LineCount, 'Table must be added as a single rvsTable item');
  CheckEquals(rvsTable, ItemStyle(0));

  lTable := TRVTableItem(fMarkdownView.Engine.Items[0].Obj);
  CheckEquals(2, lTable.RowCount, 'Header row + 1 data row');
  CheckEquals(3, lTable.ColCount, '3 columns');

  // Проверка выравнивания и флага заголовка
  CheckTrue(lTable[0][0].IsHeader);
  CheckEquals(Ord(taLeftJustify), Ord(lTable[0][0].Alignment));
  CheckEquals(Ord(taCenter), Ord(lTable[0][1].Alignment));
  CheckEquals(Ord(taRightJustify), Ord(lTable[0][2].Alignment));

  // Проверка инлайн-стилей и экранированного символа \| внутри ячеек
  CheckFalse(lTable[1][0].IsHeader);
  CheckEquals('code', lTable[1][0].GetPlainText);
  CheckEquals(fMarkdownView.GetStyleIndex(mskInlineCode), lTable[1][0].Spans[0].StyleNo);

  CheckEquals('bold', lTable[1][1].GetPlainText);
  CheckEquals(fMarkdownView.GetStyleIndex(mskBold), lTable[1][1].Spans[0].StyleNo);

  CheckEquals('a | b', lTable[1][2].GetPlainText);
end;

initialization
  RegisterTest('TMarkdownView', TTestMarkdownView.Suite);

end.
