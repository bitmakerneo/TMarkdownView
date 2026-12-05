unit ufrmMain;

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs,
  StdCtrls, ExtCtrls, MarkdownView, RichViewCore;

type
  TfrmMain = class(TForm)
    procedure FormCreate(Sender: TObject);
  private
    fTopPanel: TPanel;
    fStatusLabel: TLabel;
    fMemo: TMemo;
    fSplitter: TSplitter;
    fMarkdownView: TMarkdownView;
    fOpenDialog: TOpenDialog;
    fCurrentFileName: string;

    procedure LoadSampleMarkdown;
    procedure LoadMarkdownFile(const aFileName: string);

    procedure OnMemoChange(aSender: TObject);
    procedure OnLinkClick(const aSender: TObject; const aUrl: string);
    procedure OnBtnOpenClick(aSender: TObject);
    procedure OnBtnSampleClick(aSender: TObject);
    procedure OnBtnExportHTMLClick(aSender: TObject);
  public
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

uses
  ShellAPI,

  RichViewCoreEngine;

{ TfrmMain }

procedure TfrmMain.FormCreate(Sender: TObject);
var
  Btn: TButton;
begin
  Caption := 'TMarkdownView - Live Markdown Preview Demo';
  Width := 1024;
  Height := 680;
  Position := poScreenCenter;

  fOpenDialog := TOpenDialog.Create(Self);
  fOpenDialog.Filter := 'Markdown files (*.md;*.markdown)|*.md;*.markdown|All files (*.*)|*.*';

  // Верхняя панель инструментов
  fTopPanel := TPanel.Create(Self);
  fTopPanel.Parent := Self;
  fTopPanel.Align := alTop;
  fTopPanel.Height := 40;
  fTopPanel.BevelOuter := bvNone;

  Btn := TButton.Create(Self);
  Btn.Parent := fTopPanel;
  Btn.SetBounds(8, 8, 110, 25);
  Btn.Caption := 'Open .md File...';
  Btn.OnClick := OnBtnOpenClick;

  Btn := TButton.Create(Self);
  Btn.Parent := fTopPanel;
  Btn.SetBounds(124, 8, 110, 25);
  Btn.Caption := 'Reset Sample';
  Btn.OnClick := OnBtnSampleClick;

  Btn := TButton.Create(Self);
  Btn.Parent := fTopPanel;
  Btn.SetBounds(240, 8, 110, 25);
  Btn.Caption := 'Export HTML';
  Btn.OnClick := OnBtnExportHTMLClick;

  fStatusLabel := TLabel.Create(Self);
  fStatusLabel.Parent := fTopPanel;
  fStatusLabel.SetBounds(365, 13, 600, 16);
  fStatusLabel.Caption := 'Edit Markdown on the left to see live rendering on the right';

  // Левая панель: редактор Markdown
  fMemo := TMemo.Create(Self);
  fMemo.Parent := Self;
  fMemo.Align := alLeft;
  fMemo.Width := 440;
  fMemo.ScrollBars := ssBoth;
  fMemo.WordWrap := False;
  fMemo.Font.Name := 'Courier New';
  fMemo.Font.Size := 10;
  fMemo.OnChange := OnMemoChange;

  // Разделитель
  fSplitter := TSplitter.Create(Self);
  fSplitter.Parent := Self;
  fSplitter.Left := fMemo.Width + 1;
  fSplitter.Align := alLeft;
  fSplitter.Width := 5;

  // Правая панель: рендерер TMarkdownView
  fMarkdownView := TMarkdownView.Create(Self);
  fMarkdownView.Parent := Self;
  fMarkdownView.Align := alClient;
  fMarkdownView.OnLinkClick := OnLinkClick;

  LoadSampleMarkdown;
end;

procedure TfrmMain.LoadMarkdownFile(const aFileName: string);
begin
  if not FileExists(aFileName) then
    Exit;

  fCurrentFileName := aFileName;
  fMarkdownView.LoadFromFile(fCurrentFileName);

  fMemo.OnChange := nil;
  try
    fMemo.Lines.Assign(fMarkdownView.MarkdownLines);
  finally
    fMemo.OnChange := OnMemoChange;
  end;
  
  fStatusLabel.Caption := 'Loaded: ' + fCurrentFileName;
end;

procedure TfrmMain.LoadSampleMarkdown;
begin
  fCurrentFileName := '';
  fMemo.Lines.BeginUpdate;
  try
    fMemo.Lines.Clear;
    fMemo.Lines.Add('# TMarkdownView Demo');
    fMemo.Lines.Add('');
    fMemo.Lines.Add('Welcome to **TMarkdownView** - a lightweight Markdown viewer built on top of `TRichView`.');
    fMemo.Lines.Add('');
    fMemo.Lines.Add('## 1. Inline Text Formatting');
    fMemo.Lines.Add('You can combine **bold**, *italic*, ***bold italic***, ~~strikethrough~~, and `inline code` inside any paragraph.');
    fMemo.Lines.Add('Escaped characters like \*asterisks\* and \`backticks\` are rendered literally.');
    fMemo.Lines.Add('');
    fMemo.Lines.Add('## 2. Links & Checkpoints');
    fMemo.Lines.Add('Visit [StudioGM Software](https://studiogm.us) or jump directly to internal headings:');
    fMemo.Lines.Add('- Jump to [Lists Section](#3-lists)');
    fMemo.Lines.Add('- Jump to [Code Blocks Section](#4-code-blocks--quotes)');
    fMemo.Lines.Add('');
    fMemo.Lines.Add('---');
    fMemo.Lines.Add('');
    fMemo.Lines.Add('## 3. Lists');
    fMemo.Lines.Add('- First unordered item');
    fMemo.Lines.Add('  - Nested item level 1');
    fMemo.Lines.Add('    - Nested item level 2');
    fMemo.Lines.Add('- Second item with **bold text** and a [link](https://github.com)');
    fMemo.Lines.Add('');
    fMemo.Lines.Add('1. First ordered item');
    fMemo.Lines.Add('2. Second ordered item with `inline code`');
    fMemo.Lines.Add('3. Third ordered item');
    fMemo.Lines.Add('');
    fMemo.Lines.Add('## 4. Code Blocks & Quotes');
    fMemo.Lines.Add('> "Simplicity is prerequisite for reliability." - Edsger W. Dijkstra');
    fMemo.Lines.Add('');
    fMemo.Lines.Add('```pascal');
    fMemo.Lines.Add('procedure HelloMarkdown;');
    fMemo.Lines.Add('begin');
    fMemo.Lines.Add('  MarkdownView.MarkdownText := ''# Hello, Delphi!'';');
    fMemo.Lines.Add('end;');
    fMemo.Lines.Add('```');
    fMemo.Lines.Add('');
    fMemo.Lines.Add('### Heading Level 3');
    fMemo.Lines.Add('#### Heading Level 4');
    fMemo.Lines.Add('##### Heading Level 5');
    fMemo.Lines.Add('###### Heading Level 6');
  finally
    fMemo.Lines.EndUpdate;
  end;
  fMarkdownView.MarkdownLines := fMemo.Lines;
end;

procedure TfrmMain.OnMemoChange(aSender: TObject);
begin
  fMarkdownView.MarkdownLines := fMemo.Lines;
end;

procedure TfrmMain.OnLinkClick(const aSender: TObject; const aUrl: string);
var
  i: Integer;
  lAnchorName, lTargetFile: string;
begin
  fStatusLabel.Caption := 'Clicked link: ' + aUrl;

  // 1. Поддержка внутренних якорных ссылок вида #section-name
  if (aUrl <> '') and (aUrl[1] = '#') then
  begin
    lAnchorName := Copy(aUrl, 2, Length(aUrl));
    for i := 0 to fMarkdownView.Engine.CheckPointCount - 1 do
      if SameText(fMarkdownView.Engine.CheckPoints[i].Name, lAnchorName) then
      begin
        fMarkdownView.ScrollTo(fMarkdownView.GetCheckPointY(i));
        Exit;
      end;
  end;

  // 2. Внешние веб-ссылки
  if (Pos('http://', LowerCase(aUrl)) = 1) or
     (Pos('https://', LowerCase(aUrl)) = 1) then
  begin
    ShellExecute(Handle, 'open', PChar(aUrl), nil{Parameters}, nil{Directory}, SW_SHOWNORMAL);
    Exit;
  end;

  // 3. Относительные локальные Markdown-файлы (README.md, README.ru.md и т.д.)
  lTargetFile := ExpandFileName(ExtractFilePath(fCurrentFileName) + aUrl);
  if not FileExists(LTargetFile) then
    lTargetFile := ExpandFileName(ExtractFilePath(Application.ExeName) + aUrl);

  if FileExists(LTargetFile) then
    LoadMarkdownFile(lTargetFile) // ваш метод загрузки файла и обновления левого Memo
  else
    ShellExecute(Handle, 'open', PChar(aUrl), nil{Parameters}, nil{Directory}, SW_SHOWNORMAL);
end;

procedure TfrmMain.OnBtnOpenClick(aSender: TObject);
begin
  if fOpenDialog.InitialDir = '' then
    fOpenDialog.InitialDir := ExtractFilePath(Application.ExeName);

  if fOpenDialog.Execute then
  begin
    fOpenDialog.InitialDir := ExtractFilePath(fOpenDialog.FileName);
    LoadMarkdownFile(fOpenDialog.FileName);
  end;
end;

procedure TfrmMain.OnBtnSampleClick(aSender: TObject);
begin
  LoadSampleMarkdown;
  fStatusLabel.Caption := 'Sample document restored';
end;

procedure TfrmMain.OnBtnExportHTMLClick(aSender: TObject);
var
  OutFile: string;
begin
  OutFile := ExtractFilePath(Application.ExeName) + 'markdown_export.html';
  if fMarkdownView.SaveHTML(OutFile, 'Markdown Export', 'md_img_', [rvsoOverrideImages]) then
    ShowMessage('Exported HTML to: ' + OutFile)
  else
    ShowMessage('Failed to export HTML');
end;

end.
