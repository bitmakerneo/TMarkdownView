unit MarkdownView;

{$I sgmVersions.inc}
{$WARN UNSAFE_TYPE OFF}
{$WARN UNSAFE_CODE OFF}
{$WARN UNSAFE_CAST OFF}

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms,
  {$IFDEF DELPHI_XE2_UP}
  System.UITypes,
  {$ENDIF}
  RichViewCore;

type
  { Индексы стилей Markdown в таблице TRVStyle }
  TMarkdownStyleKind = (
    mskNormal,      // Обычный текст (rvsNormal)
    mskH1,          // Заголовок # (rvsHeading)
    mskH2,          // Заголовок ## (rvsSubheading)
    mskBold,        // **Жирный** (rvsKeyword)
    mskLink,        // [Ссылка](url) (rvsJump1)
    mskLinkVisited, // Посещённая ссылка (rvsJump2)
    mskH3,          // Заголовок ###
    mskH4,          // Заголовок ####
    mskH5,          // Заголовок #####
    mskH6,          // Заголовок ######
    mskItalic,      // *Курсив*
    mskBoldItalic,  // ***Жирный курсив***
    mskStrikeOut,   // ~~Зачёркнутый~~
    mskInlineCode,  // `Инлайн код`
    mskCodeBlock,   // ``` Блок кода ```
    mskBlockquote,  // > Цитата
    mskListMarker   // Маркер списка (• или 1.)
  );

  TMDLinkClickEvent = procedure(const aSender: TObject; const aUrl: string) of object;

  TMarkdownView = class(TRichView)
  private
    fInternalStyle: TRVStyle;
    fMarkdownText: TStringList;
    fLinks: TStringList;
    fStyleMap: array[TMarkdownStyleKind] of Integer;
    fBasePath: string;
    fAutoFormat: Boolean;
    fOnLinkClick: TMDLinkClickEvent;

    function GetMarkdownStrings: TStrings;
    procedure SetMarkdownStrings(const aValue: TStrings);
    function GetMarkdownSource: string;
    procedure SetMarkdownSource(const aValue: string);
    procedure OnMarkdownStringsChange(aSender: TObject);

    procedure InternalJump(const aSender: TRichView; const aId: Integer);
    procedure InternalURLNeeded(const aSender: TRichView; const aId: Integer; var aUrl: string);

    procedure ParseDocument;
    procedure ParseParagraphInline(const aLine: string; const aBaseStyle: TMarkdownStyleKind; const aStartFromNewLine: Boolean);
    function GetInlineStyle(const aBold, aItalic, aStrike: Boolean; const aBaseStyle: TMarkdownStyleKind): Integer;
    function TryParseLinkOrImage(const S: string; aStartPos: Integer; out aEndPos: Integer; out aCaptionText, aTargetURL: string; out aIsImage: Boolean): Boolean;
    function ResolveImagePath(const aRawPath: string): string;
    procedure AppendImageFromFile(const aImagePath: string);

    procedure ParseCellInline(const aCell: TRVTableCell; const aCellText: string; const aDefaultStyle: TMarkdownStyleKind);
    function TryParseTable(var aLineIndex: Integer): Boolean;
  protected
    procedure InitDefaultMarkdownStyles; virtual;
    function GetDesignCaption: string; override;
  public
    constructor Create(aOwner: TComponent); override;
    destructor Destroy; override;

    procedure ResetDefaultStyles;
    procedure Rebuild;
    procedure LoadFromFile(const aFileName: string);
    procedure LoadFromStream(const aStream: TStream);
    function GetStyleIndex(const aKind: TMarkdownStyleKind): Integer;
    function GetLinkURL(const aJumpId: Integer): string;

    property InternalStyle: TRVStyle read fInternalStyle;
    property Links: TStringList read fLinks;
  published
    property MarkdownLines: TStrings read GetMarkdownStrings write SetMarkdownStrings;
    property MarkdownText: string read GetMarkdownSource write SetMarkdownSource stored False;
    property BasePath: string read fBasePath write fBasePath;
    property AutoFormat: Boolean read fAutoFormat write fAutoFormat default True;
    property OnLinkClick: TMDLinkClickEvent read fOnLinkClick write fOnLinkClick;
  end;

implementation

uses
  {$IFDEF DELPHI_XE2_UP}
  Vcl.Imaging.jpeg
  {$ELSE}
  jpeg
  {$ENDIF};

const
  MARKDOWNVIEW_VERSION = '1.0.0';

{$IFNDEF UNICODE}
function CharInSet(C: Char; const CharSet: TSysCharSet): Boolean;
begin
  Result := C in CharSet;
end;
{$ENDIF}

function IsHorizontalRule(const aTrimmedLine: string): Boolean;
var
  Ch: Char;
  i, lCount: Integer;
begin
  Result := False;
  if Length(aTrimmedLine) < 3 then
    Exit;

  Ch := aTrimmedLine[1];
  if not CharInSet(Ch, ['-', '*', '_']) then
    Exit;

  lCount := 0;
  for i := 1 to Length(aTrimmedLine) do
  begin
    if aTrimmedLine[i] = Ch then
      Inc({var}lCount)
    else if aTrimmedLine[i] <> ' ' then
      Exit;
  end;

  Result := lCount >= 3;
end;

function MakeSlug(const aTitle: string): string;
var
  Ch: Char;
  S: string;
  i: Integer;
begin
  Result := '';
  S := AnsiLowerCase(Trim(aTitle));
  for i := 1 to Length(S) do
  begin
    Ch := S[i];
    if Ch = ' ' then
      Result := Result + '-'
    else if not CharInSet(Ch, ['!', '@', '#', '$', '%', '^', '&', '*', '(', ')',
                        '+', '=', '{', '}', '[', ']', '|', '\', ':', ';',
                        '"', '''', '<', '>', ',', '.', '?', '/']) then
      Result := Result + Ch;
  end;
end;

{ Работа с таблицами }

type
  TAlignmentArray = array of TAlignment;

function IsTableSeparatorLine(const S: string; out aAlignments: TAlignmentArray): Boolean;
var
  lTrimmed, lCellPart: string;
  lHasLeftColon, lHasRightColon: Boolean;
  lPos, lNextPipe, aColumnIndex, lDashCount, lLength: Integer;
begin
  Result := False;

  SetLength(aAlignments, 0);
  lTrimmed := Trim(S);
  if (lTrimmed = '') or (Pos('|', lTrimmed) = 0) or (Pos('-', lTrimmed) = 0) then
    Exit;

  // Убираем ведущий и завершающий разделители '|'
  if lTrimmed[1] = '|' then
    Delete(lTrimmed, 1, 1);
  if (lTrimmed <> '') and (lTrimmed[Length(lTrimmed)] = '|') then
    Delete(lTrimmed, Length(lTrimmed), 1);

  if lTrimmed = '' then
    Exit;

  aColumnIndex := 0;
  lPos := 1;
  while lPos <= Length(lTrimmed) + 1 do
  begin
    lNextPipe := lPos;
    while (lNextPipe <= Length(lTrimmed)) and (lTrimmed[lNextPipe] <> '|') do
      Inc({var}lNextPipe);

    lCellPart := Trim(Copy(lTrimmed, lPos, lNextPipe - lPos));
    lLength := Length(lCellPart);
    if lLength = 0 then
      Exit;

    lHasLeftColon := lCellPart[1] = ':';
    lHasRightColon := lCellPart[lLength] = ':';

    while (lLength > 0) and (lCellPart[lLength] = ':') do
      Dec({var}lLength);
    if lHasLeftColon then
      Delete({var}lCellPart, 1, 1);
    if lHasRightColon and (lCellPart <> '') then
      Delete({var}lCellPart, Length(lCellPart), 1);

    for lDashCount := 1 to Length(lCellPart) do
      if lCellPart[lDashCount] <> '-' then
        Exit;

    if Length(lCellPart) < 1 then
      Exit;

    SetLength(aAlignments, aColumnIndex + 1);
    if lHasLeftColon and lHasRightColon then
      aAlignments[aColumnIndex] := taCenter
    else if lHasRightColon then
      aAlignments[aColumnIndex] := taRightJustify
    else
      aAlignments[aColumnIndex] := taLeftJustify;

    Inc({var}aColumnIndex);
    lPos := lNextPipe + 1;
  end;

  Result := aColumnIndex > 0;
end;

procedure SplitTableRow(const S: string; const aCells: TStrings);
var
  lInCode: Boolean;
  i, lLength: Integer;
  lTrimmed, lCurrentCell: string;
begin
  aCells.Clear;
  lTrimmed := Trim(S);
  if lTrimmed = '' then
    Exit;

  if lTrimmed[1] = '|' then
    Delete({var}lTrimmed, 1, 1);
  if (lTrimmed <> '') and (lTrimmed[Length(lTrimmed)] = '|') then
    Delete({var}lTrimmed, Length(lTrimmed), 1);

  lCurrentCell := '';
  lInCode := False;
  i := 1;
  lLength := Length(lTrimmed);
  while i <= lLength do
  begin
    if (lTrimmed[i] = '\') and (i < lLength) and (lTrimmed[i + 1] = '|') then
    begin
      lCurrentCell := lCurrentCell + '|';
      Inc({var}i, 2);

      Continue;
    end;
    if lTrimmed[i] = '`' then
      lInCode := not lInCode;

    if (lTrimmed[i] = '|') and (not lInCode) then
    begin
      aCells.Add(Trim(lCurrentCell));
      lCurrentCell := '';
    end
    else
      lCurrentCell := lCurrentCell + lTrimmed[i];
    Inc({var}i);
  end;

  aCells.Add(Trim(lCurrentCell));
end;

{ TMarkdownView }

constructor TMarkdownView.Create(aOwner: TComponent);
begin
  inherited Create(aOwner);

  fInternalStyle := TRVStyle.Create(nil);
  Style := fInternalStyle;
  InitDefaultMarkdownStyles;

  fMarkdownText := TStringList.Create;
  fMarkdownText.OnChange := OnMarkdownStringsChange;

  fLinks := TStringList.Create;
  fAutoFormat := True;
  LeftMargin := 12;
  RightMargin := 12;

  OnJump := InternalJump;
  OnURLNeeded := InternalURLNeeded;
end;

destructor TMarkdownView.Destroy;
begin
  OnJump := nil;
  OnURLNeeded := nil;
  fLinks.Free;
  fMarkdownText.Free;
  Style := nil;
  fInternalStyle.Free;
  inherited Destroy;
end;

procedure TMarkdownView.InitDefaultMarkdownStyles;
var
  Kind: TMarkdownStyleKind;
  Idx: Integer;
  FontSans, FontMono: string;
begin
  {$IFDEF DELPHI_2007_UP}
  FontSans := 'Segoe UI';
  FontMono := 'Consolas';
  {$ELSE}
  FontSans := 'Tahoma';
  FontMono := 'Courier New';
  {$ENDIF}

  fInternalStyle.Color := clWindow;
  fInternalStyle.HoverColor := clRed;
  fInternalStyle.SelColor := clHighlight;
  fInternalStyle.SelTextColor := clHighlightText;

  // Очищаем пользовательские стили, оставляя базовые (0..LAST_DEFAULT_STYLE_NO)
  while fInternalStyle.TextStyles.Count > LAST_DEFAULT_STYLE_NO + 1 do
    fInternalStyle.DeleteTextStyle(fInternalStyle.TextStyles.Count - 1);

  // Маппинг первых 6 стилей на стандартные индексы TRVStyle
  fStyleMap[mskNormal]      := rvsNormal;
  fStyleMap[mskH1]          := rvsHeading;
  fStyleMap[mskH2]          := rvsSubheading;
  fStyleMap[mskBold]        := rvsKeyword;
  fStyleMap[mskLink]        := rvsJump1;
  fStyleMap[mskLinkVisited] := rvsJump2;

  // Создаём дополнительные стили Markdown
  for Kind := mskH3 to High(TMarkdownStyleKind) do
    fStyleMap[Kind] := fInternalStyle.AddTextStyle;

  // Настройка параметров каждого стиля
  for Kind := Low(TMarkdownStyleKind) to High(TMarkdownStyleKind) do
  begin
    Idx := fStyleMap[Kind];
    fInternalStyle.TextStyles[Idx].FontName := FontSans;
    fInternalStyle.TextStyles[Idx].Size := 10;
    fInternalStyle.TextStyles[Idx].Color := clWindowText;
    fInternalStyle.TextStyles[Idx].Style := [];

    case Kind of
      mskH1:
        begin
          fInternalStyle.TextStyles[Idx].Size := 20;
          fInternalStyle.TextStyles[Idx].Style := [fsBold];
          fInternalStyle.TextStyles[Idx].Color := $00222222;
        end;
      mskH2:
        begin
          fInternalStyle.TextStyles[Idx].Size := 16;
          fInternalStyle.TextStyles[Idx].Style := [fsBold];
          fInternalStyle.TextStyles[Idx].Color := $00333333;
        end;
      mskH3:
        begin
          fInternalStyle.TextStyles[Idx].Size := 13;
          fInternalStyle.TextStyles[Idx].Style := [fsBold];
          fInternalStyle.TextStyles[Idx].Color := $00333333;
        end;
      mskH4:
        begin
          fInternalStyle.TextStyles[Idx].Size := 11;
          fInternalStyle.TextStyles[Idx].Style := [fsBold];
          fInternalStyle.TextStyles[Idx].Color := $00444444;
        end;
      mskH5:
        begin
          fInternalStyle.TextStyles[Idx].Size := 10;
          fInternalStyle.TextStyles[Idx].Style := [fsBold];
          fInternalStyle.TextStyles[Idx].Color := $00555555;
        end;
      mskH6:
        begin
          fInternalStyle.TextStyles[Idx].Size := 10;
          fInternalStyle.TextStyles[Idx].Style := [fsBold, fsItalic];
          fInternalStyle.TextStyles[Idx].Color := clGrayText;
        end;
      mskBold:
        begin
          fInternalStyle.TextStyles[Idx].Style := [fsBold];
        end;
      mskItalic:
        begin
          fInternalStyle.TextStyles[Idx].Style := [fsItalic];
        end;
      mskBoldItalic:
        begin
          fInternalStyle.TextStyles[Idx].Style := [fsBold, fsItalic];
        end;
      mskStrikeOut:
        begin
          fInternalStyle.TextStyles[Idx].Style := [fsStrikeOut];
          fInternalStyle.TextStyles[Idx].Color := clGrayText;
        end;
      mskInlineCode:
        begin
          fInternalStyle.TextStyles[Idx].FontName := FontMono;
          fInternalStyle.TextStyles[Idx].Size := 10;
          fInternalStyle.TextStyles[Idx].Color := $002B2BC7; // тёмно-малиновый оттенок
        end;
      mskCodeBlock:
        begin
          fInternalStyle.TextStyles[Idx].FontName := FontMono;
          fInternalStyle.TextStyles[Idx].Size := 9;
          fInternalStyle.TextStyles[Idx].Color := $00664411; // тёмно-синий/сланцевый
        end;
      mskBlockquote:
        begin
          fInternalStyle.TextStyles[Idx].Style := [fsItalic];
          fInternalStyle.TextStyles[Idx].Color := clGrayText;
        end;
      mskListMarker:
        begin
          fInternalStyle.TextStyles[Idx].Style := [fsBold];
          fInternalStyle.TextStyles[Idx].Color := clNavy;
        end;
      mskLink:
        begin
          fInternalStyle.TextStyles[Idx].Style := [fsUnderline];
          fInternalStyle.TextStyles[Idx].Color := $00CC6600; // классический синий
        end;
      mskLinkVisited:
        begin
          fInternalStyle.TextStyles[Idx].Style := [fsUnderline];
          fInternalStyle.TextStyles[Idx].Color := clPurple;
        end;
    end;
  end;
end;

procedure TMarkdownView.ResetDefaultStyles;
begin
  InitDefaultMarkdownStyles;
  if fAutoFormat then
    Rebuild;
end;

function TMarkdownView.GetStyleIndex(const aKind: TMarkdownStyleKind): Integer;
begin
  Result := fStyleMap[aKind];
end;

function TMarkdownView.GetLinkURL(const aJumpId: Integer): string;
begin
  if (aJumpId >= 0) and (aJumpId < fLinks.Count) then
    Result := fLinks[aJumpId]
  else
    Result := '';
end;

function TMarkdownView.GetMarkdownStrings: TStrings;
begin
  Result := fMarkdownText;
end;

procedure TMarkdownView.SetMarkdownStrings(const aValue: TStrings);
begin
  fMarkdownText.Assign(aValue);
end;

function TMarkdownView.GetMarkdownSource: string;
begin
  Result := fMarkdownText.Text;
end;

procedure TMarkdownView.SetMarkdownSource(const aValue: string);
begin
  fMarkdownText.Text := aValue;
end;

procedure TMarkdownView.OnMarkdownStringsChange(aSender: TObject);
begin
  if fAutoFormat then
    Rebuild;
end;

procedure TMarkdownView.Rebuild;
begin
  ParseDocument;
  Format;
  Invalidate;
end;

procedure TMarkdownView.LoadFromFile(const aFileName: string);
var
  lFileStream: TFileStream;
begin
  fBasePath := ExtractFilePath(ExpandFileName(aFileName));
  lFileStream := TFileStream.Create(aFileName, fmOpenRead or fmShareDenyWrite);
  try
    LoadFromStream(lFileStream);
  finally
    lFileStream.Free;
  end;
end;

procedure TMarkdownView.LoadFromStream(const aStream: TStream);
{$IFNDEF UNICODE}
var
  lRawStr, lConverted: string;
{$ENDIF}
begin
  {$IFDEF UNICODE}
  fMarkdownText.LoadFromStream(aStream, TEncoding.UTF8);
  {$ELSE}
  SetLength(lRawStr, aStream.Size - aStream.Position);
  if lRawStr <> '' then
    aStream.ReadBuffer(Pointer(lRawStr)^, Length(lRawStr));
  // Убираем UTF-8 BOM (EF BB BF), если он присутствует
  if Copy(lRawStr, 1, 3) = #$EF#$BB#$BF then
    Delete(lRawStr, 1, 3);
  if lRawStr <> '' then
  begin
    lConverted := UTF8ToAnsi(lRawStr);
    if lConverted <> '' then
      fMarkdownText.Text := lConverted
    else
      fMarkdownText.Text := lRawStr;
  end
  else
    fMarkdownText.Clear;
  {$ENDIF}
end;

procedure TMarkdownView.InternalJump(const aSender: TRichView; const aId: Integer);
var
  lUrl: string;
begin
  lUrl := GetLinkURL(aId);
  if Assigned(fOnLinkClick) then
    fOnLinkClick(Self, lUrl);
end;

procedure TMarkdownView.InternalURLNeeded(const aSender: TRichView; const aId: Integer; var aUrl: string);
begin
  aUrl := GetLinkURL(aId);
end;

function TMarkdownView.GetInlineStyle(const aBold, aItalic, aStrike: Boolean; const aBaseStyle: TMarkdownStyleKind): Integer;
begin
  if aStrike then
    Result := fStyleMap[mskStrikeOut]
  else if aBold and aItalic then
    Result := fStyleMap[mskBoldItalic]
  else if aBold then
    Result := fStyleMap[mskBold]
  else if aItalic then
    Result := fStyleMap[mskItalic]
  else
    Result := fStyleMap[aBaseStyle];
end;

function TMarkdownView.TryParseLinkOrImage(const S: string; aStartPos: Integer; out aEndPos: Integer; out aCaptionText, aTargetURL: string; out aIsImage: Boolean): Boolean;
var
  P, lBracketClose, lParenOpen, lParenClose, lLength: Integer;
begin
  Result := False;

  lLength := Length(S);
  P := aStartPos;
  aIsImage := (P <= lLength) and (S[P] = '!');
  if aIsImage then
    Inc(P);

  if (P > lLength) or (S[P] <> '[') then
    Exit;

  lBracketClose := P + 1;
  while (lBracketClose <= lLength) and (S[lBracketClose] <> ']') do
    Inc(lBracketClose);
  if lBracketClose > lLength then
    Exit;

  lParenOpen := lBracketClose + 1;
  if (lParenOpen > lLength) or (S[lParenOpen] <> '(') then
    Exit;

  lParenClose := lParenOpen + 1;
  while (lParenClose <= lLength) and (S[lParenClose] <> ')') do
    Inc(lParenClose);
  if lParenClose > lLength then
    Exit;

  aCaptionText := Copy(S, P + 1, lBracketClose - P - 1);
  aTargetURL := Trim(Copy(S, lParenOpen + 1, lParenClose - lParenOpen - 1));
  aEndPos := lParenClose + 1;

  Result := True;
end;

function TMarkdownView.ResolveImagePath(const aRawPath: string): string;
begin
  Result := aRawPath;
  if (Result = '') or (Pos('://', Result) > 0) then
    Exit;
  Result := StringReplace(Result, '/', PathDelim, [rfReplaceAll]);
  if (ExtractFileDrive(Result) = '') and (Result[1] <> PathDelim) and (fBasePath <> '') then
    Result := IncludeTrailingPathDelimiter(fBasePath) + Result;
end;

procedure TMarkdownView.AppendImageFromFile(const aImagePath: string);
var
  lFullPath: string;
  lPicture: TPicture;
  lSourceBitmap, lBitmap: TBitmap;
  lTargetWidth, lTargetHeight, lMaxWidth: Integer;
begin
  lFullPath := ResolveImagePath(aImagePath);
  if (lFullPath = '') or (not FileExists(lFullPath)) then
    Exit;

  lPicture := TPicture.Create;
  try
    try
      lPicture.LoadFromFile(lFullPath);
      if Assigned(lPicture.Graphic) and (not lPicture.Graphic.Empty) then
      begin
        lTargetWidth := lPicture.Width;
        lTargetHeight := lPicture.Height;

        lMaxWidth := ClientWidth - (LeftMargin + RightMargin) - 16;
        if (lMaxWidth > 100) and (lTargetWidth > lMaxWidth) then
        begin
          lTargetHeight := MulDiv(lTargetHeight, lMaxWidth, lTargetWidth);
          lTargetWidth := lMaxWidth;
        end;

        lBitmap := TBitmap.Create;
        try
          lBitmap.PixelFormat := pf24bit;
          lBitmap.Width := lTargetWidth;
          lBitmap.Height := lTargetHeight;

          if (lTargetWidth <> lPicture.Width) or (lTargetHeight <> lPicture.Height) then
          begin
            // Переносим JPEG/Graphic в промежуточный Bitmap, чтобы применить WinAPI HALFTONE
            lSourceBitmap := TBitmap.Create;
            try
              lSourceBitmap.PixelFormat := pf24bit;
              lSourceBitmap.Width := lPicture.Width;
              lSourceBitmap.Height := lPicture.Height;
              lSourceBitmap.Canvas.Draw(0, 0, lPicture.Graphic);

              SetStretchBltMode(lBitmap.Canvas.Handle, HALFTONE);
              SetBrushOrgEx(lBitmap.Canvas.Handle, 0, 0, nil);
              Windows.StretchBlt(
                lBitmap.Canvas.Handle, 0, 0, lTargetWidth, lTargetHeight,
                lSourceBitmap.Canvas.Handle, 0, 0, lSourceBitmap.Width, lSourceBitmap.Height,
                SRCCOPY);
            finally
              lSourceBitmap.Free;
            end;
          end
          else
            lBitmap.Canvas.Draw(0, 0, lPicture.Graphic);

          AddPicture(lBitmap, True);
          lBitmap := nil;
        finally
          lBitmap.Free;
        end;
      end;
    except
      // Игнорируем повреждённые или неподдерживаемые файлы изображений
    end;
  finally
    lPicture.Free;
  end;
end;

procedure TMarkdownView.ParseParagraphInline(const aLine: string; const aBaseStyle: TMarkdownStyleKind; const aStartFromNewLine: Boolean);

  procedure _FlushBuffer(var aBuffer: string; aBold, aItalic, aStrike: Boolean; var aFirstChunk: Boolean);
  var
    lStyleIndex: Integer;
  begin
    if aBuffer = '' then
      Exit;

    lStyleIndex := GetInlineStyle(aBold, aItalic, aStrike, aBaseStyle);
    if aFirstChunk and aStartFromNewLine then
      AddFromNewLine(aBuffer, lStyleIndex)
    else
      Add(aBuffer, lStyleIndex);

    aFirstChunk := False;
    aBuffer := '';
  end;

var
  i, lLength, lNextPos, lCloseTick: Integer;
  lBuffer, lCaptionText, lTargetUrl, lCodeText: string;
  lBold, lItalic, lStrike, lIsImage, lFirstChunk: Boolean;
begin
  lBuffer := '';
  lBold := False;
  lItalic := False;
  lStrike := False;
  lFirstChunk := True;
  i := 1;
  lLength := Length(aLine);

  while i <= lLength do
  begin
    // Экранирование обратным слэшем
    if (aLine[i] = '\') and (i < lLength) and
       CharInSet(aLine[i + 1], ['\', '`', '*', '_', '{', '}', '[', ']', '(', ')', '#', '+', '-', '.', '!', '~']) then
    begin
      lBuffer := lBuffer + aLine[i + 1];
      Inc(i, 2);

      Continue;
    end;

    // Инлайн-код `...`
    if aLine[i] = '`' then
    begin
      lCloseTick := i + 1;
      while (lCloseTick <= lLength) and (aLine[lCloseTick] <> '`') do
        Inc(lCloseTick);
      if lCloseTick <= lLength then
      begin
        _FlushBuffer({var}lBuffer, lBold, lItalic, lStrike, {var}lFirstChunk);
        lCodeText := Copy(aLine, i + 1, lCloseTick - i - 1);
        if lFirstChunk and aStartFromNewLine then
          AddFromNewLine(lCodeText, fStyleMap[mskInlineCode])
        else
          Add(lCodeText, fStyleMap[mskInlineCode]);
        lFirstChunk := False;
        i := lCloseTick + 1;

        Continue;
      end;
    end;

    // Ссылка [text](url) или картинка ![alt](url)
    if (aLine[i] = '[') or ((aLine[i] = '!') and (i < lLength) and (aLine[i + 1] = '[')) then
    begin
      if TryParseLinkOrImage(aLine, i, {out}lNextPos, {out}lCaptionText, {out}lTargetUrl, {out}lIsImage) then
      begin
        _FlushBuffer({var}lBuffer, lBold, lItalic, lStrike, {var}lFirstChunk);
        if lIsImage then
        begin
          if FileExists(ResolveImagePath(lTargetUrl)) then
          begin
            AppendImageFromFile(lTargetUrl);
            lFirstChunk := True;
          end
          else
          begin
            if lCaptionText = '' then
              lCaptionText := lTargetUrl;
            if lFirstChunk and aStartFromNewLine then
              AddFromNewLine('[' + lCaptionText + ']', fStyleMap[mskItalic])
            else
              Add('[' + lCaptionText + ']', fStyleMap[mskItalic]);
            lFirstChunk := False;
          end;
        end
        else
        begin
          if lCaptionText = '' then
            lCaptionText := lTargetUrl;
          fLinks.Add(lTargetUrl);
          if lFirstChunk and aStartFromNewLine then
            AddFromNewLine(lCaptionText, fStyleMap[mskLink])
          else
            Add(lCaptionText, fStyleMap[mskLink]);
          lFirstChunk := False;
        end;
        i := lNextPos;

        Continue;
      end;
    end;

    // Автоссылки http://... или https://...
    if (Copy(aLine, i, 7) = 'http://') or (Copy(aLine, i, 8) = 'https://') then
    begin
      _FlushBuffer({var}lBuffer, lBold, lItalic, lStrike, {var}lFirstChunk);
      lNextPos := i;
      while (lNextPos <= lLength) and not CharInSet(aLine[lNextPos], [' ', #9, ')', ']', '>', '"', '''']) do
        Inc({var}lNextPos);
      // Отбрасываем завершающие знаки препинания в конце предложения
      while (lNextPos > i) and CharInSet(aLine[lNextPos - 1], ['.', ',', ';', ':', '!', '?']) do
        Dec({var}lNextPos);
      lTargetUrl := Copy(aLine, i, lNextPos - i);
      fLinks.Add(lTargetUrl);
      if lFirstChunk and aStartFromNewLine then
        AddFromNewLine(lTargetUrl, fStyleMap[mskLink])
      else
        Add(lTargetUrl, fStyleMap[mskLink]);
      lFirstChunk := False;
      i := lNextPos;

      Continue;
    end;
    
    // Зачёркнутый текст ~~...~~
    if (i < lLength) and (aLine[i] = '~') and (aLine[i + 1] = '~') then
    begin
      _FlushBuffer({var}lBuffer, lBold, lItalic, lStrike, {var}lFirstChunk);
      lStrike := not lStrike;
      Inc({var}i, 2);

      Continue;
    end;

    // Тройное выделение *** или ___
    if (i + 1 < lLength) and (((aLine[i] = '*') and (aLine[i + 1] = '*') and (aLine[i + 2] = '*')) or
       ((aLine[i] = '_') and (aLine[i + 1] = '_') and (aLine[i + 2] = '_'))) then
    begin
      _FlushBuffer({var}lBuffer, lBold, lItalic, lStrike, {var}lFirstChunk);
      lBold := not lBold;
      lItalic := not lItalic;
      Inc({var}i, 3);

      Continue;
    end;

    // Жирный текст ** или __
    if (i < lLength) and (((aLine[i] = '*') and (aLine[i + 1] = '*')) or
       ((aLine[i] = '_') and (aLine[i + 1] = '_'))) then
    begin
      _FlushBuffer({var}lBuffer, lBold, lItalic, lStrike, {var}lFirstChunk);
      lBold := not lBold;
      Inc({var}i, 2);

      Continue;
    end;

    // Курсив * или _
    if (aLine[i] = '*') or (aLine[i] = '_') then
    begin
      _FlushBuffer({var}lBuffer, lBold, lItalic, lStrike, {var}lFirstChunk);
      lItalic := not lItalic;
      Inc({var}i);

      Continue;
    end;

    lBuffer := lBuffer + aLine[i];
    Inc({var}i);
  end;

  _FlushBuffer({var}lBuffer, lBold, lItalic, lStrike, {var}lFirstChunk);
  if lFirstChunk and aStartFromNewLine then
    AddFromNewLine('', fStyleMap[aBaseStyle]);
end;

procedure TMarkdownView.ParseDocument;

  procedure _FlushParagraph(var aParagraphBuf: string);
  begin
    if aParagraphBuf <> '' then
    begin
      ParseParagraphInline(aParagraphBuf, mskNormal, True);
      aParagraphBuf := '';
    end;
  end;

  function _IsOrderedListItem(const S: string; out NumPrefix, RestText: string): Boolean;
  var
    k: Integer;
  begin
    Result := False;
    k := 1;
    while (k <= Length(S)) and CharInSet(S[k], ['0'..'9']) do
      Inc(k);
    if (k > 1) and (k < Length(S)) and CharInSet(S[k], ['.', ')']) and (S[k + 1] = ' ') then
    begin
      NumPrefix := Copy(S, 1, k) + ' ';
      RestText := Copy(S, k + 2, Length(S));
      Result := True;
    end;
  end;

var
  i, LeadSpaces, HeadingLevel, DotPos, IndentLevel: Integer;
  RawLine, Trimmed, lContent, Prefix, FenceMarker, ParagraphBuf: string;
  InCodeBlock: Boolean;
  HeadingKind: TMarkdownStyleKind;
  Alignments: TAlignmentArray;
begin
  Clear;
  fLinks.Clear;
  InCodeBlock := False;
  FenceMarker := '';
  ParagraphBuf := '';
  
  i := 0;
  while i < fMarkdownText.Count do
  begin
    RawLine := fMarkdownText[i];
    Trimmed := Trim(RawLine);
    Inc(i); // сразу сдвигаем на следующую строку

    // 1. Блоки кода ``` или ~~~
    if InCodeBlock then
    begin
      if (FenceMarker <> '') and (Copy(Trimmed, 1, 3) = FenceMarker) then
      begin
        InCodeBlock := False;
        FenceMarker := '';
        AddFromNewLine('', fStyleMap[mskNormal]);
      end
      else
        AddFromNewLine('    ' + RawLine, fStyleMap[mskCodeBlock]);
      Continue;
    end;

    if (Copy(Trimmed, 1, 3) = '```') or (Copy(Trimmed, 1, 3) = '~~~') then
    begin
      _FlushParagraph({var}ParagraphBuf);
      InCodeBlock := True;
      FenceMarker := Copy(Trimmed, 1, 3);
      Continue;
    end;

    // 2. Пустая строка — завершение абзаца
    if Trimmed = '' then
    begin
      _FlushParagraph({var}ParagraphBuf);
      if LineCount > 0 then
        AddFromNewLine('', fStyleMap[mskNormal]);
      Continue;
    end;

    // 3. Горизонтальный разделитель (---, ***, ___)
    if IsHorizontalRule(Trimmed) then
    begin
      _FlushParagraph({var}ParagraphBuf);
      AddBreak;
      Continue;
    end;

    // 3.5. Таблицы GFM (| Col1 | Col2 | + | :--- | ---: |)
    if (Pos('|', Trimmed) > 0) and (i < fMarkdownText.Count) then
    begin
      if IsTableSeparatorLine(fMarkdownText[i], Alignments) then
      begin
        _FlushParagraph({var}ParagraphBuf);
        Dec(i); // возвращаем на строку заголовка таблицы
        if TryParseTable(i) then
        begin
          Inc(i); // переходим к строке после таблицы
          Continue;
        end;
        Inc(i);
      end;
    end;

    // 4. Заголовки ATX (# .. ######)
    if (Trimmed <> '') and (Trimmed[1] = '#') then
    begin
      HeadingLevel := 0;
      while (HeadingLevel < Length(Trimmed)) and (HeadingLevel < 6) and
            (Trimmed[HeadingLevel + 1] = '#') do
        Inc(HeadingLevel);

      if (HeadingLevel > 0) and
         ((HeadingLevel = Length(Trimmed)) or (Trimmed[HeadingLevel + 1] = ' ')) then
      begin
        _FlushParagraph({var}ParagraphBuf);
        lContent := Trim(Copy(Trimmed, HeadingLevel + 1, Length(Trimmed)));
        // Убираем закрывающие символы # в конце заголовка, если есть
        while (lContent <> '') and (lContent[Length(lContent)] = '#') do
          Delete({var}lContent, Length(lContent), 1);
        lContent := Trim(lContent);

        AddNamedCheckPoint(MakeSlug(lContent));
        case HeadingLevel of
          1: HeadingKind := mskH1;
          2: HeadingKind := mskH2;
          3: HeadingKind := mskH3;
          4: HeadingKind := mskH4;
          5: HeadingKind := mskH5;
        else
          HeadingKind := mskH6;
        end;
        ParseParagraphInline(lContent, HeadingKind, True);
        Continue;
      end;
    end;

    // 5. Цитаты (> ...)
    if (Trimmed <> '') and (Trimmed[1] = '>') then
    begin
      _FlushParagraph({var}ParagraphBuf);
      lContent := Copy(Trimmed, 2, Length(Trimmed));
      if (lContent <> '') and (lContent[1] = ' ') then
        System.Delete({var}lContent, 1, 1);
      AddFromNewLine('  | ', fStyleMap[mskListMarker]);
      ParseParagraphInline(lContent, mskBlockquote, False);
      Continue;
    end;

    // Считаем отступ для вложенных списков
    LeadSpaces := 0;
    while (LeadSpaces < Length(RawLine)) and (RawLine[LeadSpaces + 1] = ' ') do
      Inc(LeadSpaces);
    IndentLevel := LeadSpaces div 2;

    // 6. Маркированные списки (- , * , + )
    if (Length(Trimmed) >= 2) and CharInSet(Trimmed[1], ['-', '*', '+']) and (Trimmed[2] = ' ') then
    begin
      _FlushParagraph({var}ParagraphBuf);
      lContent := Copy(Trimmed, 3, Length(Trimmed));
      Prefix := StringOfChar(' ', 2 + IndentLevel * 3) + '* ';
      AddFromNewLine(Prefix, fStyleMap[mskListMarker]);
      ParseParagraphInline(lContent, mskNormal, False);
      Continue;
    end;

    // 7. Нумерованные списки (1. , 2) )
    if _IsOrderedListItem(Trimmed, Prefix, lContent) then
    begin
      _FlushParagraph({var}ParagraphBuf);
      DotPos := IndentLevel * 3;
      AddFromNewLine(StringOfChar(' ', 2 + DotPos) + Prefix, fStyleMap[mskListMarker]);
      ParseParagraphInline(lContent, mskNormal, False);
      Continue;
    end;

    // 8. Обычный текст абзаца
    if ParagraphBuf = '' then
      ParagraphBuf := Trimmed
    else
      ParagraphBuf := ParagraphBuf + ' ' + Trimmed;
  end;

  _FlushParagraph({var}ParagraphBuf);
end;

function TMarkdownView.GetDesignCaption: string;
begin
  Result := ClassName + ' v' + MARKDOWNVIEW_VERSION;
end;

procedure TMarkdownView.ParseCellInline(const aCell: TRVTableCell; const aCellText: string; const aDefaultStyle: TMarkdownStyleKind);

  procedure _FlushCellBuffer(var aBuffer: string; const aBold, aItalic, aStrike: Boolean);
  begin
    if aBuffer = '' then
      Exit;

    aCell.AddText(aBuffer, GetInlineStyle(aBold, aItalic, aStrike, aDefaultStyle));

    aBuffer := '';
  end;

var
  lBuffer: string;
  i, lLength, lCloseTick: Integer;
  lBold, lItalic, lStrike: Boolean;
begin
  lBuffer := '';
  lBold := False;
  lItalic := False;
  lStrike := False;
  i := 1;
  lLength := Length(aCellText);

  while i <= lLength do
  begin
    if (aCellText[i] = '\') and (i < lLength) and
       CharInSet(aCellText[i + 1], ['\', '`', '*', '_', '{', '}', '[', ']', '(', ')', '#', '+', '-', '.', '!', '~', '|']) then
    begin
      lBuffer := lBuffer + aCellText[i + 1];
      Inc({var}i, 2);

      Continue;
    end;

    if aCellText[i] = '`' then
    begin
      lCloseTick := i + 1;
      while (lCloseTick <= lLength) and (aCellText[lCloseTick] <> '`') do
        Inc({var}lCloseTick);

      if lCloseTick <= lLength then
      begin
        _FlushCellBuffer({var}lBuffer, lBold, lItalic,lStrike);
        aCell.AddText(Copy(aCellText, i + 1, lCloseTick - i - 1), fStyleMap[mskInlineCode]);
        i := lCloseTick + 1;

        Continue;
      end;
    end;

    if (i < lLength) and (aCellText[i] = '~') and (aCellText[i + 1] = '~') then
    begin
      _FlushCellBuffer({var}lBuffer, lBold, lItalic,lStrike);
      lStrike := not lStrike;
      Inc({var}i, 2);

      Continue;
    end;

    if (i + 1 < lLength) and (((aCellText[i] = '*') and (aCellText[i + 1] = '*') and (aCellText[i + 2] = '*')) or
       ((aCellText[i] = '_') and (aCellText[i + 1] = '_') and (aCellText[i + 2] = '_'))) then
    begin
      _FlushCellBuffer({var}lBuffer, lBold, lItalic,lStrike);
      lBold := not lBold;
      lItalic := not lItalic;
      Inc({var}i, 3);

      Continue;
    end;

    if (i < lLength) and (((aCellText[i] = '*') and (aCellText[i + 1] = '*')) or
       ((aCellText[i] = '_') and (aCellText[i + 1] = '_'))) then
    begin
      _FlushCellBuffer({var}lBuffer, lBold, lItalic,lStrike);
      lBold := not lBold;
      Inc({var}i, 2);

      Continue;
    end;

    if (aCellText[i] = '*') or (aCellText[i] = '_') then
    begin
      _FlushCellBuffer({var}lBuffer, lBold, lItalic,lStrike);
      lItalic := not lItalic;
      Inc({var}i);

      Continue;
    end;

    lBuffer := lBuffer + aCellText[i];
    Inc({var}i);
  end;

  _FlushCellBuffer({var}lBuffer, lBold, lItalic,lStrike);
end;

function TMarkdownView.TryParseTable(var aLineIndex: Integer): Boolean;
var
  Alignments: TAlignmentArray;
  CellTexts: TStringList;
  Table: TRVTableItem;
  Row: TRVTableRow;
  Cell: TRVTableCell;
  c, ColCount: Integer;
  Align: TAlignment;
  RowLine: string;
begin
  Result := False;
  if aLineIndex + 1 >= fMarkdownText.Count then
    Exit;

  if (Pos('|', fMarkdownText[aLineIndex]) = 0) or
     (not IsTableSeparatorLine(fMarkdownText[aLineIndex + 1], Alignments)) then
    Exit;

  CellTexts := TStringList.Create;
  try
    // 1. Заголовок таблицы (LineIndex)
    SplitTableRow(fMarkdownText[aLineIndex], CellTexts);
    if CellTexts.Count = 0 then
      Exit;

    ColCount := Length(Alignments);
    if CellTexts.Count > ColCount then
      ColCount := CellTexts.Count;

    Table := AddTable;
    Row := Table.AddRow;
    for c := 0 to ColCount - 1 do
    begin
      if c < Length(Alignments) then
        Align := Alignments[c]
      else
        Align := taLeftJustify;

      Cell := Row.AddCell(Align, True);
      if c < CellTexts.Count then
        ParseCellInline(Cell, CellTexts[c], mskBold);
    end;

    // 2. Строки данных (начиная с LineIndex + 2)
    Inc(aLineIndex, 2);
    while aLineIndex < fMarkdownText.Count do
    begin
      RowLine := Trim(fMarkdownText[aLineIndex]);
      if (RowLine = '') or (Pos('|', RowLine) = 0) then
        Break;

      SplitTableRow(RowLine, CellTexts);
      Row := Table.AddRow;
      for c := 0 to ColCount - 1 do
      begin
        if c < Length(Alignments) then
          Align := Alignments[c]
        else
          Align := taLeftJustify;

        Cell := Row.AddCell(Align, False);
        if c < CellTexts.Count then
          ParseCellInline(Cell, CellTexts[c], mskNormal);
      end;
      Inc(aLineIndex);
    end;

    // Возвращаем индекс на последнюю обработанную строку, т.к. цикл for сделает Inc(i)
    Dec(aLineIndex);
    Result := True;
  finally
    CellTexts.Free;
  end;
end;

end.
