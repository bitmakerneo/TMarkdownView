unit uTestMarkdownViewFMX;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics,
  DUnitX.TestFramework,
  RichViewCoreEngine, RichViewCoreFMX, MarkdownParserEngine, MarkdownViewFMX;

type
  [TestFixture]
  TTestMarkdownViewFMX = class
  private
    fForm: TForm;
    fMD: TMarkdownViewFMX;
    fLastClickedUrl: string;
    procedure HandleLinkClick(const aSender: TObject; const aUrl: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    [Test]
    procedure TestHeadingsAndSlugs;
    [Test]
    procedure TestInlineFormattingAndEscapes;
    [Test]
    procedure TestLinksAutoLinksAndCallback;
    [Test]
    procedure TestListsBlockquotesAndHorizontalRule;
    [Test]
    procedure TestFencedCodeBlock;
    [Test]
    procedure TestGFMTableParsingAndAlignment;
    [Test]
    procedure TestLoadFromUTF8StreamAndHTML;
    [Test]
    procedure TestImageLoadingAndFallback;
  end;

implementation

procedure TTestMarkdownViewFMX.Setup;
begin
  fForm := TForm.CreateNew(nil);
  fForm.Width := 640;
  fForm.Height := 480;
  fMD := TMarkdownViewFMX.Create(fForm);
  fMD.Parent := fForm;
  fMD.Width := 600;
  fMD.Height := 440;
  fMD.OnLinkClick := HandleLinkClick;
  fLastClickedUrl := '';
end;

procedure TTestMarkdownViewFMX.TearDown;
begin
  fForm.Free;
end;

procedure TTestMarkdownViewFMX.HandleLinkClick(const aSender: TObject; const aUrl: string);
begin
  fLastClickedUrl := aUrl;
end;

procedure TTestMarkdownViewFMX.TestHeadingsAndSlugs;
begin
  fMD.MarkdownText :=
    '# Main Title' + sLineBreak +
    '## Sub Section 2' + sLineBreak +
    '###### Tiny Heading';

  Assert.AreEqual(6, fMD.LineCount);
  Assert.AreEqual(rvsCheckPoint, fMD.Engine.Items[0].StyleNo);
  Assert.AreEqual('main-title', fMD.Engine.Items[0].Text);
  Assert.AreEqual('Main Title', fMD.Engine.Items[1].Text);
  Assert.AreEqual(fMD.GetStyleIndex(mskH1), fMD.Engine.Items[1].StyleNo);
  Assert.AreEqual(fMD.GetStyleIndex(mskH2), fMD.Engine.Items[3].StyleNo);
  Assert.AreEqual(fMD.GetStyleIndex(mskH6), fMD.Engine.Items[5].StyleNo);
end;

procedure TTestMarkdownViewFMX.TestInlineFormattingAndEscapes;
begin
  fMD.MarkdownText := 'Text **bold** *italic* ***both*** ~~strike~~ `code` \*lit\*';

  Assert.IsTrue(fMD.LineCount >= 11);
  Assert.AreEqual('Text ', fMD.Engine.Items[0].Text);
  Assert.AreEqual('bold', fMD.Engine.Items[1].Text);
  Assert.AreEqual(fMD.GetStyleIndex(mskBold), fMD.Engine.Items[1].StyleNo);
  Assert.AreEqual('italic', fMD.Engine.Items[3].Text);
  Assert.AreEqual(fMD.GetStyleIndex(mskItalic), fMD.Engine.Items[3].StyleNo);
  Assert.AreEqual('both', fMD.Engine.Items[5].Text);
  Assert.AreEqual(fMD.GetStyleIndex(mskBoldItalic), fMD.Engine.Items[5].StyleNo);
  Assert.AreEqual('strike', fMD.Engine.Items[7].Text);
  Assert.AreEqual(fMD.GetStyleIndex(mskStrikeOut), fMD.Engine.Items[7].StyleNo);
  Assert.AreEqual('code', fMD.Engine.Items[9].Text);
  Assert.AreEqual(fMD.GetStyleIndex(mskInlineCode), fMD.Engine.Items[9].StyleNo);
  Assert.AreEqual(' *lit*', fMD.Engine.Items[10].Text);
end;

procedure TTestMarkdownViewFMX.TestLinksAutoLinksAndCallback;
begin
  fMD.MarkdownText := 'Visit [GitHub](https://github.com) and https://studiogm.us now.';

  Assert.AreEqual(2, fMD.Links.Count);
  Assert.AreEqual('https://github.com', fMD.GetLinkURL(0));
  Assert.AreEqual('https://studiogm.us', fMD.GetLinkURL(1));

  fMD.OnJump(fMD, 1);
  Assert.AreEqual('https://studiogm.us', fLastClickedUrl);
end;

procedure TTestMarkdownViewFMX.TestListsBlockquotesAndHorizontalRule;
begin
  fMD.MarkdownText :=
    '> Quote line' + sLineBreak +
    '---' + sLineBreak +
    '* Bullet 1' + sLineBreak +
    '1. Ordered 1';

  Assert.AreEqual('  | ', fMD.Engine.Items[0].Text);
  Assert.AreEqual(fMD.GetStyleIndex(mskListMarker), fMD.Engine.Items[0].StyleNo);
  Assert.AreEqual('Quote line', fMD.Engine.Items[1].Text);
  Assert.AreEqual(fMD.GetStyleIndex(mskBlockquote), fMD.Engine.Items[1].StyleNo);
  Assert.AreEqual(rvsBreak, fMD.Engine.Items[2].StyleNo);
  Assert.AreEqual('  * ', fMD.Engine.Items[3].Text);
  Assert.AreEqual('Bullet 1', fMD.Engine.Items[4].Text);
  Assert.AreEqual('  1. ', fMD.Engine.Items[5].Text);
  Assert.AreEqual('Ordered 1', fMD.Engine.Items[6].Text);
end;

procedure TTestMarkdownViewFMX.TestFencedCodeBlock;
begin
  fMD.MarkdownText :=
    '```delphi' + sLineBreak +
    'WriteLn(''Hello'');' + sLineBreak +
    '```';

  Assert.AreEqual(2, fMD.LineCount);
  Assert.AreEqual('    WriteLn(''Hello'');', fMD.Engine.Items[0].Text);
  Assert.AreEqual(fMD.GetStyleIndex(mskCodeBlock), fMD.Engine.Items[0].StyleNo);
end;

procedure TTestMarkdownViewFMX.TestGFMTableParsingAndAlignment;
var
  lTable: TRVTableItem;
begin
  fMD.MarkdownText :=
    '| ColL | ColC | ColR |' + sLineBreak +
    '| :--- | :---: | ---: |' + sLineBreak +
    '| A | **B** | `C` |';

  Assert.AreEqual(1, fMD.LineCount);
  Assert.AreEqual(rvsTable, fMD.Engine.Items[0].StyleNo);

  lTable := TRVTableItem(fMD.Engine.Items[0].Obj);
  Assert.AreEqual(2, lTable.RowCount);
  Assert.AreEqual(taLeftJustify, lTable[0][0].Alignment);
  Assert.AreEqual(taCenter, lTable[0][1].Alignment);
  Assert.AreEqual(taRightJustify, lTable[0][2].Alignment);
  Assert.IsTrue(lTable[0][0].IsHeader);
  Assert.IsFalse(lTable[1][0].IsHeader);
  Assert.AreEqual('B', lTable[1][1].GetPlainText);
  Assert.AreEqual('C', lTable[1][2].GetPlainText);
end;

procedure TTestMarkdownViewFMX.TestLoadFromUTF8StreamAndHTML;
var
  lStream: TStringStream;
  lHtmlPath: string;
  lHtmlStrings: TStringList;
begin
  lStream := TStringStream.Create('# Привет, FMX!' + sLineBreak + 'Текст на русском.', TEncoding.UTF8);
  try
    fMD.LoadFromStream(lStream);
  finally
    lStream.Free;
  end;

  Assert.AreEqual('Привет, FMX!', fMD.Engine.Items[1].Text);
  Assert.AreEqual('Текст на русском.', fMD.Engine.Items[2].Text);

  lHtmlPath := ExtractFilePath(ParamStr(0)) + 'test_md_fmx_export.html';
  if FileExists(lHtmlPath) then
    DeleteFile(lHtmlPath);

  lHtmlStrings := TStringList.Create;
  try
    Assert.IsTrue(fMD.SaveHTML(lHtmlPath, 'MD Export', 'img_', [TRVSaveOption.rvsoOverrideImages]));
    lHtmlStrings.LoadFromFile(lHtmlPath, TEncoding.UTF8);
    Assert.IsTrue(Pos('Привет, FMX!', lHtmlStrings.Text) > 0);
  finally
    lHtmlStrings.Free;
    if FileExists(lHtmlPath) then
      DeleteFile(lHtmlPath);
  end;
end;

procedure TTestMarkdownViewFMX.TestImageLoadingAndFallback;
var
  lImgPath: string;
  lBmp: TBitmap;
begin
  fMD.BasePath := ExtractFilePath(ParamStr(0));
  lImgPath := fMD.BasePath + 'test_md_pic.png';
  if FileExists(lImgPath) then
    DeleteFile(lImgPath);

  lBmp := TBitmap.Create(40, 20);
  try
    if lBmp.Canvas.BeginScene then
    try
      lBmp.Clear(TAlphaColorRec.Blue);
    finally
      lBmp.Canvas.EndScene;
    end;
    lBmp.SaveToFile(lImgPath);
  finally
    lBmp.Free;
  end;

  try
    fMD.MarkdownText :=
      '![Existing](test_md_pic.png)' + sLineBreak +
      '![Missing Picture](non_existent_12345.png)';

    Assert.AreEqual(rvsPicture, fMD.Engine.Items[0].StyleNo);
    Assert.AreEqual('[Missing Picture]', fMD.Engine.Items[2].Text);
    Assert.AreEqual(fMD.GetStyleIndex(mskItalic), fMD.Engine.Items[2].StyleNo);
  finally
    if FileExists(lImgPath) then
      DeleteFile(lImgPath);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTestMarkdownViewFMX);

end.