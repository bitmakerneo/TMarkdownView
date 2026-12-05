unit ufrmMainFMX;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Math,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs,
  FMX.StdCtrls, FMX.Layouts, FMX.Memo, FMX.Objects, FMX.ListBox,
  FMX.Controls.Presentation,
  RichViewCoreEngine, RichViewCoreFMX, MarkdownParserEngine, MarkdownViewFMX;

type
  TfrmMainFMX = class(TForm)
    procedure FormCreate(Sender: TObject);
  private
    fEditor: TMemo;
    fMarkdownView: TMarkdownViewFMX;
    fRVPrint: TRVPrintFMX;
    fStatusLabel: TLabel;
    fInitialDir: string;

    procedure OnEditorChangeTracking(Sender: TObject);
    procedure OnLinkClick(const aSender: TObject; const aUrl: string);
    procedure OnOpenClick(Sender: TObject);
    procedure OnExportHTMLClick(Sender: TObject);
    procedure OnSampleClick(Sender: TObject);
    procedure OnPreviewClick(Sender: TObject);
    function GetSampleMarkdown: string;
  end;

var
  frmMainFMX: TfrmMainFMX;

implementation

{$R *.fmx}

type
  TFMXPreviewController = class
  public
    RVPrint: TRVPrintFMX;
    PreviewForm: TForm;
    ScrollBox: TScrollBox;
    BgRect: TRectangle;
    Img: TImage;
    LblPage: TLabel;
    BtnPrev, BtnNext: TButton;
    CbZoom: TComboBox;
    PageBmp: TBitmap;
    CurrentPage, TotalPages: Integer;
    constructor Create;
    destructor Destroy; override;
    procedure RenderCurrentPage;
    procedure UpdateZoomLayout(Sender: TObject);
    procedure OnPrevClick(Sender: TObject);
    procedure OnNextClick(Sender: TObject);
  end;

constructor TFMXPreviewController.Create;
begin
  inherited Create;
  PageBmp := TBitmap.Create;
end;

destructor TFMXPreviewController.Destroy;
begin
  PageBmp.Free;
  inherited Destroy;
end;

procedure TFMXPreviewController.RenderCurrentPage;
begin
  RVPrint.MakePreview(CurrentPage, PageBmp, 96);
  Img.Bitmap.Assign(PageBmp);
  PreviewForm.Caption := Format('Markdown FMX Print Preview - Page %d of %d', [CurrentPage, TotalPages]);
  LblPage.Text := Format('Page %d / %d', [CurrentPage, TotalPages]);
  BtnPrev.Enabled := CurrentPage > 1;
  BtnNext.Enabled := CurrentPage < TotalPages;
  UpdateZoomLayout(nil);
end;

procedure TFMXPreviewController.UpdateZoomLayout(Sender: TObject);
const
  Margin = 14.0;
var
  AvailW, AvailH, TargetW, TargetH, PosX, PosY: Single;
  Scale, ScaleX, ScaleY: Single;
begin
  if PageBmp.IsEmpty then
    Exit;

  ScrollBox.ViewportPosition := PointF(0, 0);
  AvailW := Max(50.0, ScrollBox.Width - Margin * 2);
  AvailH := Max(50.0, ScrollBox.Height - Margin * 2);

  case CbZoom.ItemIndex of
    0:
      begin
        ScaleX := AvailW / PageBmp.Width;
        ScaleY := AvailH / PageBmp.Height;
        Scale := Min(ScaleX, ScaleY);
      end;
    1:
      Scale := (AvailW - 18.0) / PageBmp.Width;
    2: Scale := 1.0;
    3: Scale := 1.5;
    4: Scale := 2.0;
  else
    Scale := 1.0;
  end;

  TargetW := PageBmp.Width * Scale;
  TargetH := PageBmp.Height * Scale;

  if TargetW < ScrollBox.Width - Margin * 2 then
    PosX := (ScrollBox.Width - TargetW) * 0.5
  else
    PosX := Margin;

  if TargetH < ScrollBox.Height - Margin * 2 then
    PosY := (ScrollBox.Height - TargetH) * 0.5
  else
    PosY := Margin;

  Img.SetBounds(PosX, PosY, TargetW, TargetH);
  ScrollBox.RealignContent;
end;

procedure TFMXPreviewController.OnPrevClick(Sender: TObject);
begin
  if CurrentPage > 1 then
  begin
    Dec(CurrentPage);
    RenderCurrentPage;
  end;
end;

procedure TFMXPreviewController.OnNextClick(Sender: TObject);
begin
  if CurrentPage < TotalPages then
  begin
    Inc(CurrentPage);
    RenderCurrentPage;
  end;
end;

{ TMainMarkdownFMXForm }

procedure TfrmMainFMX.FormCreate(Sender: TObject);
var
  lTopBar, lStatusBar: TLayout;
  lBtnOpen, lBtnExport, lBtnSample, lBtnPreview: TButton;
  lSplitter: TSplitter;
begin
  Caption := 'TMarkdownViewFMX Demo (FireMonkey)';
  Width := 1120;
  Height := 720;
  Position := TFormPosition.ScreenCenter;

  fRVPrint := TRVPrintFMX.Create(Self);

  lTopBar := TLayout.Create(Self);
  lTopBar.Parent := Self;
  lTopBar.Align := TAlignLayout.Top;
  lTopBar.Height := 42;
  lTopBar.Padding.Rect := RectF(8, 6, 8, 6);

  lBtnOpen := TButton.Create(Self);
  lBtnOpen.Parent := lTopBar;
  lBtnOpen.Align := TAlignLayout.Left;
  lBtnOpen.Position.X := 8;
  lBtnOpen.Width := 105;
  lBtnOpen.Margins.Right := 6;
  lBtnOpen.Text := 'Open .md...';
  lBtnOpen.OnClick := OnOpenClick;

  lBtnExport := TButton.Create(Self);
  lBtnExport.Parent := lTopBar;
  lBtnExport.Align := TAlignLayout.Left;
  lBtnExport.Position.X := 120;
  lBtnExport.Width := 115;
  lBtnExport.Margins.Right := 6;
  lBtnExport.Text := 'Export HTML';
  lBtnExport.OnClick := OnExportHTMLClick;

  lBtnSample := TButton.Create(Self);
  lBtnSample.Parent := lTopBar;
  lBtnSample.Align := TAlignLayout.Left;
  lBtnSample.Position.X := 242;
  lBtnSample.Width := 105;
  lBtnSample.Margins.Right := 6;
  lBtnSample.Text := 'Reset Sample';
  lBtnSample.OnClick := OnSampleClick;

  lBtnPreview := TButton.Create(Self);
  lBtnPreview.Parent := lTopBar;
  lBtnPreview.Align := TAlignLayout.Left;
  lBtnPreview.Position.X := 354;
  lBtnPreview.Width := 115;
  lBtnPreview.Text := 'Print Preview';
  lBtnPreview.OnClick := OnPreviewClick;

  lStatusBar := TLayout.Create(Self);
  lStatusBar.Parent := Self;
  lStatusBar.Align := TAlignLayout.Bottom;
  lStatusBar.Height := 26;
  lStatusBar.Padding.Rect := RectF(10, 2, 10, 2);

  fStatusLabel := TLabel.Create(Self);
  fStatusLabel.Parent := lStatusBar;
  fStatusLabel.Align := TAlignLayout.Client;
  fStatusLabel.Text := 'Ready. Edit Markdown on the left to see live FMX rendering on the right.';

  fEditor := TMemo.Create(Self);
  fEditor.Parent := Self;
  fEditor.Align := TAlignLayout.Left;
  fEditor.Width := 460;
  fEditor.Margins.Left := 8;
  fEditor.Margins.Bottom := 4;
  fEditor.TextSettings.Font.Family := 'Consolas';
  fEditor.TextSettings.Font.Size := 13;
  fEditor.WordWrap := True;
  fEditor.OnChangeTracking := OnEditorChangeTracking;

  lSplitter := TSplitter.Create(Self);
  lSplitter.Parent := Self;
  lSplitter.Align := TAlignLayout.Left;
  lSplitter.Width := 5;

  fMarkdownView := TMarkdownViewFMX.Create(Self);
  fMarkdownView.Parent := Self;
  fMarkdownView.Align := TAlignLayout.Client;
  fMarkdownView.Margins.Right := 8;
  fMarkdownView.Margins.Bottom := 4;
  fMarkdownView.OnLinkClick := OnLinkClick;

  OnSampleClick(nil);

  fInitialDir := ExtractFilePath(ParamStr(0));
end;

procedure TfrmMainFMX.OnEditorChangeTracking(Sender: TObject);
begin
  fMarkdownView.MarkdownText := fEditor.Text;
end;

procedure TfrmMainFMX.OnLinkClick(const aSender: TObject; const aUrl: string);
begin
  fStatusLabel.Text := 'Link clicked: ' + aUrl;
  if (Length(aUrl) > 1) and (aUrl[1] = '#') then
    fMarkdownView.ScrollToY(fMarkdownView.GetCheckPointY(0));
end;

procedure TfrmMainFMX.OnOpenClick(Sender: TObject);
var
  lDlg: TOpenDialog;
begin
  lDlg := TOpenDialog.Create(Self);
  try
    lDlg.Filter := 'Markdown files (*.md;*.markdown)|*.md;*.markdown|All files (*.*)|*.*';
    lDlg.InitialDir := fInitialDir;
    if lDlg.Execute then
    begin
      fInitialDir := ExtractFilePath(lDlg.FileName);
      fMarkdownView.LoadFromFile(lDlg.FileName);
      fEditor.OnChangeTracking := nil;
      try
        fEditor.Text := fMarkdownView.MarkdownText;
      finally
        fEditor.OnChangeTracking := OnEditorChangeTracking;
      end;
      fStatusLabel.Text := 'Loaded: ' + lDlg.FileName;
    end;
  finally
    lDlg.Free;
  end;
end;

procedure TfrmMainFMX.OnExportHTMLClick(Sender: TObject);
var
  lDlg: TSaveDialog;
begin
  lDlg := TSaveDialog.Create(Self);
  try
    lDlg.Filter := 'HTML files (*.html)|*.html';
    lDlg.DefaultExt := 'html';
    lDlg.FileName := 'markdown_export.html';
    if lDlg.Execute then
    begin
      if fMarkdownView.SaveHTML(lDlg.FileName, 'Markdown Export', 'md_img_', [TRVSaveOption.rvsoOverrideImages]) then
        fStatusLabel.Text := 'Exported HTML to: ' + lDlg.FileName;
    end;
  finally
    lDlg.Free;
  end;
end;

procedure TfrmMainFMX.OnSampleClick(Sender: TObject);
begin
  fEditor.Text := GetSampleMarkdown;
  fMarkdownView.MarkdownText := fEditor.Text;
  fStatusLabel.Text := 'Sample Markdown document loaded.';
end;

procedure TfrmMainFMX.OnPreviewClick(Sender: TObject);
var
  lPages: Integer;
  lCtrl: TFMXPreviewController;
  lTopBar: TLayout;
begin
  fRVPrint.AssignSource(fMarkdownView);
  lPages := fRVPrint.FormatPages([TRVDisplayOption.rvdoImages, TRVDisplayOption.rvdoBullets], 96);
  if lPages = 0 then
    Exit;

  lCtrl := TFMXPreviewController.Create;
  try
    lCtrl.RVPrint := fRVPrint;
    lCtrl.TotalPages := lPages;
    lCtrl.CurrentPage := 1;

    lCtrl.PreviewForm := TForm.CreateNew(Self);
    try
      lCtrl.PreviewForm.Width := 680;
      lCtrl.PreviewForm.Height := 820;
      lCtrl.PreviewForm.Position := TFormPosition.ScreenCenter;
      lCtrl.PreviewForm.OnResize := lCtrl.UpdateZoomLayout;

      lTopBar := TLayout.Create(lCtrl.PreviewForm);
      lTopBar.Parent := lCtrl.PreviewForm;
      lTopBar.Align := TAlignLayout.Top;
      lTopBar.Height := 40;
      lTopBar.Padding.Rect := RectF(8, 6, 8, 6);

      lCtrl.BtnPrev := TButton.Create(lCtrl.PreviewForm);
      lCtrl.BtnPrev.Parent := lTopBar;
      lCtrl.BtnPrev.Align := TAlignLayout.Left;
      lCtrl.BtnPrev.Position.X := 8;
      lCtrl.BtnPrev.Width := 80;
      lCtrl.BtnPrev.Margins.Right := 6;
      lCtrl.BtnPrev.Text := '< Prev';
      lCtrl.BtnPrev.OnClick := lCtrl.OnPrevClick;

      lCtrl.BtnNext := TButton.Create(lCtrl.PreviewForm);
      lCtrl.BtnNext.Parent := lTopBar;
      lCtrl.BtnNext.Align := TAlignLayout.Left;
      lCtrl.BtnNext.Position.X := 94;
      lCtrl.BtnNext.Width := 80;
      lCtrl.BtnNext.Margins.Right := 10;
      lCtrl.BtnNext.Text := 'Next >';
      lCtrl.BtnNext.OnClick := lCtrl.OnNextClick;

      lCtrl.LblPage := TLabel.Create(lCtrl.PreviewForm);
      lCtrl.LblPage.Parent := lTopBar;
      lCtrl.LblPage.Align := TAlignLayout.Left;
      lCtrl.LblPage.Position.X := 180;
      lCtrl.LblPage.Width := 95;

      lCtrl.CbZoom := TComboBox.Create(lCtrl.PreviewForm);
      lCtrl.CbZoom.Parent := lTopBar;
      lCtrl.CbZoom.Align := TAlignLayout.Left;
      lCtrl.CbZoom.Position.X := 280;
      lCtrl.CbZoom.Width := 130;
      lCtrl.CbZoom.Items.Add('Fit Page');
      lCtrl.CbZoom.Items.Add('Page Width');
      lCtrl.CbZoom.Items.Add('100%');
      lCtrl.CbZoom.Items.Add('150%');
      lCtrl.CbZoom.Items.Add('200%');
      lCtrl.CbZoom.ItemIndex := 0;
      lCtrl.CbZoom.OnChange := lCtrl.UpdateZoomLayout;

      lCtrl.BgRect := TRectangle.Create(lCtrl.PreviewForm);
      lCtrl.BgRect.Parent := lCtrl.PreviewForm;
      lCtrl.BgRect.Align := TAlignLayout.Client;
      lCtrl.BgRect.Fill.Color := TAlphaColorRec.Gray;
      lCtrl.BgRect.Stroke.Kind := TBrushKind.None;

      lCtrl.ScrollBox := TScrollBox.Create(lCtrl.PreviewForm);
      lCtrl.ScrollBox.Parent := lCtrl.BgRect;
      lCtrl.ScrollBox.Align := TAlignLayout.Client;

      lCtrl.Img := TImage.Create(lCtrl.PreviewForm);
      lCtrl.Img.Parent := lCtrl.ScrollBox;
      lCtrl.Img.WrapMode := TImageWrapMode.Stretch;

      lCtrl.RenderCurrentPage;
      lCtrl.PreviewForm.ShowModal;
    finally
      lCtrl.PreviewForm.Free;
    end;
  finally
    lCtrl.Free;
  end;
end;

function TfrmMainFMX.GetSampleMarkdown: string;
begin
  Result :=
    '# TMarkdownViewFMX Demo' + sLineBreak +
    '' + sLineBreak +
    'Native cross-platform **Markdown** viewer built on top of `TRichViewFMX` and `MarkdownParserEngine`.' + sLineBreak +
    '' + sLineBreak +
    '## Text Formatting & Links' + sLineBreak +
    '' + sLineBreak +
    'Supports **bold**, *italic*, ***bold italic***, ~~strikethrough~~, `inline code`, and escaped \*asterisks\*.' + sLineBreak +
    'Clickable named link: [TRichView on GitHub](https://github.com) or auto-link https://studiogm.us' + sLineBreak +
    '' + sLineBreak +
    '> Blockquotes are rendered cleanly with subtle gray italic styling and a left bar.' + sLineBreak +
    '' + sLineBreak +
    '## Lists' + sLineBreak +
    '' + sLineBreak +
    '* Unordered item 1' + sLineBreak +
    '  * Nested sub-item A' + sLineBreak +
    '  * Nested sub-item B' + sLineBreak +
    '1. First ordered item' + sLineBreak +
    '2. Second ordered item' + sLineBreak +
    '' + sLineBreak +
    '---' + sLineBreak +
    '' + sLineBreak +
    '## GitHub Flavored Markdown Table' + sLineBreak +
    '' + sLineBreak +
    '| Component | Framework | Platforms |' + sLineBreak +
    '| :--- | :---: | ---: |' + sLineBreak +
    '| `TMarkdownView` | VCL | Windows (x86/x64) |' + sLineBreak +
    '| `TMarkdownViewFMX` | FireMonkey | Win / macOS / Linux / Mobile |' + sLineBreak +
    '| `MarkdownParserEngine` | Shared Core | Delphi 7 - Delphi 13 |' + sLineBreak +
    '' + sLineBreak +
    '## Code Block' + sLineBreak +
    '' + sLineBreak +
    '```delphi' + sLineBreak +
    'var' + sLineBreak +
    '  MD: TMarkdownViewFMX;' + sLineBreak +
    'begin' + sLineBreak +
    '  MD := TMarkdownViewFMX.Create(Self);' + sLineBreak +
    '  MD.MarkdownText := ''# Hello, FireMonkey!'';' + sLineBreak +
    'end;' + sLineBreak +
    '```';
end;

end.
