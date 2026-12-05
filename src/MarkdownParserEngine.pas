unit MarkdownParserEngine;

{$I sgmVersions.inc}
{$WARN UNSAFE_TYPE OFF}
{$WARN UNSAFE_CODE OFF}
{$WARN UNSAFE_CAST OFF}

interface

uses
  SysUtils, Classes, RichViewCoreEngine;

const
  MARKDOWNVIEW_VERSION = '1.1.0';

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
    mskListMarker   // Маркер списка (* или 1.)
  );

  TMDStyleMap = array[TMarkdownStyleKind] of Integer;
  TAlignmentArray = array of TAlignment;

  { Абстрактный адаптер целевого документа (VCL или FMX) }
  TMarkdownTargetAdapter = class
  public
    procedure Clear; virtual; abstract;
    procedure AddFromNewLine(const aText: string; const aStyleNo: Integer); virtual; abstract;
    procedure Add(const aText: string; const aStyleNo: Integer); virtual; abstract;
    procedure AddBreak; virtual; abstract;
    function AddNamedCheckPoint(const aCpName: string): Integer; virtual; abstract;
    function AddTable: TRVTableItem; virtual; abstract;
    function GetLineCount: Integer; virtual; abstract;
    procedure AppendImageFromFile(const aFullImagePath: string); virtual; abstract;
  end;

  { Платформенно-независимый движок разбора Markdown }
  TMarkdownParserEngine = class
  private
    fTarget: TMarkdownTargetAdapter;
    fLines: TStrings;
    fLinks: TStrings;
    fStyleMap: TMDStyleMap;
    fBasePath: string;

    function GetInlineStyle(const aBold, aItalic, aStrike: Boolean; const aBaseStyle: TMarkdownStyleKind): Integer;
    function TryParseLinkOrImage(const S: string; aStartPos: Integer; out aEndPos: Integer;
      out aCaptionText, aTargetURL: string; out aIsImage: Boolean): Boolean;
    procedure ParseParagraphInline(const aLine: string; const aBaseStyle: TMarkdownStyleKind; const aStartFromNewLine: Boolean);
    procedure ParseCellInline(const aCell: TRVTableCell; const aCellText: string; const aDefaultStyle: TMarkdownStyleKind);
    function TryParseTable(var aLineIndex: Integer): Boolean;
  public
    constructor Create(const aTarget: TMarkdownTargetAdapter; const aLines, aLinks: TStrings);

    function ResolveImagePath(const aRawPath: string): string;
    procedure Parse(const aStyleMap: TMDStyleMap; const aBasePath: string);
  end;

function IsHorizontalRule(const aTrimmedLine: string): Boolean;
function MakeSlug(const aTitle: string): string;
function IsTableSeparatorLine(const S: string; out aAlignments: TAlignmentArray): Boolean;
procedure SplitTableRow(const S: string; const aCells: TStrings);

implementation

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
      Inc(lCount)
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

function IsTableSeparatorLine(const S: string; out aAlignments: TAlignmentArray): Boolean;
var
  lTrimmed, lCellPart: string;
  lHasLeftColon, lHasRightColon: Boolean;
  lPos, lNextPipe, lColumnIndex, lDashCount, lLength: Integer;
begin
  Result := False;
  SetLength(aAlignments, 0);
  lTrimmed := Trim(S);
  if (lTrimmed = '') or (Pos('|', lTrimmed) = 0) or (Pos('-', lTrimmed) = 0) then
    Exit;

  if lTrimmed[1] = '|' then
    Delete(lTrimmed, 1, 1);
  if (lTrimmed <> '') and (lTrimmed[Length(lTrimmed)] = '|') then
    Delete(lTrimmed, Length(lTrimmed), 1);

  if lTrimmed = '' then
    Exit;

  lColumnIndex := 0;
  lPos := 1;
  while lPos <= Length(lTrimmed) + 1 do
  begin
    lNextPipe := lPos;
    while (lNextPipe <= Length(lTrimmed)) and (lTrimmed[lNextPipe] <> '|') do
      Inc(lNextPipe);

    lCellPart := Trim(Copy(lTrimmed, lPos, lNextPipe - lPos));
    lLength := Length(lCellPart);
    if lLength = 0 then
      Exit;

    lHasLeftColon := lCellPart[1] = ':';
    lHasRightColon := lCellPart[lLength] = ':';

    while (lLength > 0) and (lCellPart[lLength] = ':') do
      Dec(lLength);
    if lHasLeftColon then
      Delete(lCellPart, 1, 1);
    if lHasRightColon and (lCellPart <> '') then
      Delete(lCellPart, Length(lCellPart), 1);

    for lDashCount := 1 to Length(lCellPart) do
      if lCellPart[lDashCount] <> '-' then
        Exit;

    if Length(lCellPart) < 1 then
      Exit;

    SetLength(aAlignments, lColumnIndex + 1);
    if lHasLeftColon and lHasRightColon then
      aAlignments[lColumnIndex] := taCenter
    else if lHasRightColon then
      aAlignments[lColumnIndex] := taRightJustify
    else
      aAlignments[lColumnIndex] := taLeftJustify;

    Inc(lColumnIndex);
    lPos := lNextPipe + 1;
  end;

  Result := lColumnIndex > 0;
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
    Delete(lTrimmed, 1, 1);
  if (lTrimmed <> '') and (lTrimmed[Length(lTrimmed)] = '|') then
    Delete(lTrimmed, Length(lTrimmed), 1);

  lCurrentCell := '';
  lInCode := False;
  i := 1;
  lLength := Length(lTrimmed);
  while i <= lLength do
  begin
    if (lTrimmed[i] = '\') and (i < lLength) and (lTrimmed[i + 1] = '|') then
    begin
      lCurrentCell := lCurrentCell + '|';
      Inc(i, 2);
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
    Inc(i);
  end;

  aCells.Add(Trim(lCurrentCell));
end;

{ TMarkdownParserEngine }

constructor TMarkdownParserEngine.Create(const aTarget: TMarkdownTargetAdapter; const aLines, aLinks: TStrings);
begin
  inherited Create;
  fTarget := aTarget;
  fLines := aLines;
  fLinks := aLinks;
end;

function TMarkdownParserEngine.GetInlineStyle(const aBold, aItalic, aStrike: Boolean; const aBaseStyle: TMarkdownStyleKind): Integer;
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

function TMarkdownParserEngine.TryParseLinkOrImage(const S: string; aStartPos: Integer; out aEndPos: Integer;
  out aCaptionText, aTargetURL: string; out aIsImage: Boolean): Boolean;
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

function TMarkdownParserEngine.ResolveImagePath(const aRawPath: string): string;
begin
  Result := aRawPath;
  if (Result = '') or (Pos('://', Result) > 0) then
    Exit;
  Result := StringReplace(Result, '/', PathDelim, [rfReplaceAll]);
  if (ExtractFileDrive(Result) = '') and (Result[1] <> PathDelim) and (fBasePath <> '') then
    Result := IncludeTrailingPathDelimiter(fBasePath) + Result;
end;

procedure TMarkdownParserEngine.ParseParagraphInline(const aLine: string; const aBaseStyle: TMarkdownStyleKind; const aStartFromNewLine: Boolean);

  procedure _FlushBuffer(var aBuffer: string; aBold, aItalic, aStrike: Boolean; var aFirstChunk: Boolean);
  var
    lStyleIndex: Integer;
  begin
    if aBuffer = '' then
      Exit;

    lStyleIndex := GetInlineStyle(aBold, aItalic, aStrike, aBaseStyle);
    if aFirstChunk and aStartFromNewLine then
      fTarget.AddFromNewLine(aBuffer, lStyleIndex)
    else
      fTarget.Add(aBuffer, lStyleIndex);

    aFirstChunk := False;
    aBuffer := '';
  end;

var
  i, lLength, lNextPos, lCloseTick: Integer;
  lBuffer, lCaptionText, lTargetUrl, lCodeText, lFullImgPath: string;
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
    if (aLine[i] = '\') and (i < lLength) and
       CharInSet(aLine[i + 1], ['\', '`', '*', '_', '{', '}', '[', ']', '(', ')', '#', '+', '-', '.', '!', '~']) then
    begin
      lBuffer := lBuffer + aLine[i + 1];
      Inc(i, 2);
      Continue;
    end;

    if aLine[i] = '`' then
    begin
      lCloseTick := i + 1;
      while (lCloseTick <= lLength) and (aLine[lCloseTick] <> '`') do
        Inc(lCloseTick);
      if lCloseTick <= lLength then
      begin
        _FlushBuffer(lBuffer, lBold, lItalic, lStrike, lFirstChunk);
        lCodeText := Copy(aLine, i + 1, lCloseTick - i - 1);
        if lFirstChunk and aStartFromNewLine then
          fTarget.AddFromNewLine(lCodeText, fStyleMap[mskInlineCode])
        else
          fTarget.Add(lCodeText, fStyleMap[mskInlineCode]);
        lFirstChunk := False;
        i := lCloseTick + 1;
        Continue;
      end;
    end;

    if (aLine[i] = '[') or ((aLine[i] = '!') and (i < lLength) and (aLine[i + 1] = '[')) then
    begin
      if TryParseLinkOrImage(aLine, i, lNextPos, lCaptionText, lTargetUrl, lIsImage) then
      begin
        _FlushBuffer(lBuffer, lBold, lItalic, lStrike, lFirstChunk);
        if lIsImage then
        begin
          lFullImgPath := ResolveImagePath(lTargetUrl);
          if (lFullImgPath <> '') and FileExists(lFullImgPath) then
          begin
            fTarget.AppendImageFromFile(lFullImgPath);
            lFirstChunk := True;
          end
          else
          begin
            if lCaptionText = '' then
              lCaptionText := lTargetUrl;
            if lFirstChunk and aStartFromNewLine then
              fTarget.AddFromNewLine('[' + lCaptionText + ']', fStyleMap[mskItalic])
            else
              fTarget.Add('[' + lCaptionText + ']', fStyleMap[mskItalic]);
            lFirstChunk := False;
          end;
        end
        else
        begin
          if lCaptionText = '' then
            lCaptionText := lTargetUrl;
          fLinks.Add(lTargetUrl);
          if lFirstChunk and aStartFromNewLine then
            fTarget.AddFromNewLine(lCaptionText, fStyleMap[mskLink])
          else
            fTarget.Add(lCaptionText, fStyleMap[mskLink]);
          lFirstChunk := False;
        end;
        i := lNextPos;
        Continue;
      end;
    end;

    // Автоссылки http://... или https://...
    if (Copy(aLine, i, 7) = 'http://') or (Copy(aLine, i, 8) = 'https://') then
    begin
      _FlushBuffer(lBuffer, lBold, lItalic, lStrike, lFirstChunk);
      lNextPos := i;
      while (lNextPos <= lLength) and not CharInSet(aLine[lNextPos], [' ', #9, ')', ']', '>', '"', '''']) do
        Inc(lNextPos);
      while (lNextPos > i) and CharInSet(aLine[lNextPos - 1], ['.', ',', ';', ':', '!', '?']) do
        Dec(lNextPos);
      lTargetUrl := Copy(aLine, i, lNextPos - i);
      fLinks.Add(lTargetUrl);
      if lFirstChunk and aStartFromNewLine then
        fTarget.AddFromNewLine(lTargetUrl, fStyleMap[mskLink])
      else
        fTarget.Add(lTargetUrl, fStyleMap[mskLink]);
      lFirstChunk := False;
      i := lNextPos;
      Continue;
    end;

    // Зачёркнутый текст ~~...~~
    if (i < lLength) and (aLine[i] = '~') and (aLine[i + 1] = '~') then
    begin
      _FlushBuffer(lBuffer, lBold, lItalic, lStrike, lFirstChunk);
      lStrike := not lStrike;
      Inc(i, 2);
      Continue;
    end;

    // Тройное выделение *** или ___
    if (i + 1 < lLength) and (((aLine[i] = '*') and (aLine[i + 1] = '*') and (aLine[i + 2] = '*')) or
       ((aLine[i] = '_') and (aLine[i + 1] = '_') and (aLine[i + 2] = '_'))) then
    begin
      _FlushBuffer(lBuffer, lBold, lItalic, lStrike, lFirstChunk);
      lBold := not lBold;
      lItalic := not lItalic;
      Inc(i, 3);
      Continue;
    end;

    // Жирный текст ** или __
    if (i < lLength) and (((aLine[i] = '*') and (aLine[i + 1] = '*')) or
       ((aLine[i] = '_') and (aLine[i + 1] = '_'))) then
    begin
      _FlushBuffer(lBuffer, lBold, lItalic, lStrike, lFirstChunk);
      lBold := not lBold;
      Inc(i, 2);
      Continue;
    end;

    // Курсив * или _
    if (aLine[i] = '*') or (aLine[i] = '_') then
    begin
      _FlushBuffer(lBuffer, lBold, lItalic, lStrike, lFirstChunk);
      lItalic := not lItalic;
      Inc(i);
      Continue;
    end;

    lBuffer := lBuffer + aLine[i];
    Inc(i);
  end;

  _FlushBuffer(lBuffer, lBold, lItalic, lStrike, lFirstChunk);
  if lFirstChunk and aStartFromNewLine then
    fTarget.AddFromNewLine('', fStyleMap[aBaseStyle]);
end;

procedure TMarkdownParserEngine.Parse(const aStyleMap: TMDStyleMap; const aBasePath: string);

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
  fStyleMap := aStyleMap;
  fBasePath := aBasePath;

  fTarget.Clear;
  fLinks.Clear;
  InCodeBlock := False;
  FenceMarker := '';
  ParagraphBuf := '';

  i := 0;
  while i < fLines.Count do
  begin
    RawLine := fLines[i];
    Trimmed := Trim(RawLine);
    Inc(i);

    if InCodeBlock then
    begin
      if (FenceMarker <> '') and (Copy(Trimmed, 1, 3) = FenceMarker) then
      begin
        InCodeBlock := False;
        FenceMarker := '';
        fTarget.AddFromNewLine('', fStyleMap[mskNormal]);
      end
      else
        fTarget.AddFromNewLine('    ' + RawLine, fStyleMap[mskCodeBlock]);
      Continue;
    end;

    if (Copy(Trimmed, 1, 3) = '```') or (Copy(Trimmed, 1, 3) = '~~~') then
    begin
      _FlushParagraph(ParagraphBuf);
      InCodeBlock := True;
      FenceMarker := Copy(Trimmed, 1, 3);
      Continue;
    end;

    if Trimmed = '' then
    begin
      _FlushParagraph(ParagraphBuf);
      if fTarget.GetLineCount > 0 then
        fTarget.AddFromNewLine('', fStyleMap[mskNormal]);
      Continue;
    end;

    if IsHorizontalRule(Trimmed) then
    begin
      _FlushParagraph(ParagraphBuf);
      fTarget.AddBreak;
      Continue;
    end;

    if (Pos('|', Trimmed) > 0) and (i < fLines.Count) then
    begin
      if IsTableSeparatorLine(fLines[i], Alignments) then
      begin
        _FlushParagraph(ParagraphBuf);
        Dec(i);
        if TryParseTable(i) then
        begin
          Inc(i);
          Continue;
        end;
        Inc(i);
      end;
    end;

    if (Trimmed <> '') and (Trimmed[1] = '#') then
    begin
      HeadingLevel := 0;
      while (HeadingLevel < Length(Trimmed)) and (HeadingLevel < 6) and
            (Trimmed[HeadingLevel + 1] = '#') do
        Inc(HeadingLevel);

      if (HeadingLevel > 0) and
         ((HeadingLevel = Length(Trimmed)) or (Trimmed[HeadingLevel + 1] = ' ')) then
      begin
        _FlushParagraph(ParagraphBuf);
        lContent := Trim(Copy(Trimmed, HeadingLevel + 1, Length(Trimmed)));
        while (lContent <> '') and (lContent[Length(lContent)] = '#') do
          Delete(lContent, Length(lContent), 1);
        lContent := Trim(lContent);

        fTarget.AddNamedCheckPoint(MakeSlug(lContent));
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

    if (Trimmed <> '') and (Trimmed[1] = '>') then
    begin
      _FlushParagraph(ParagraphBuf);
      lContent := Copy(Trimmed, 2, Length(Trimmed));
      if (lContent <> '') and (lContent[1] = ' ') then
        Delete(lContent, 1, 1);
      fTarget.AddFromNewLine('  | ', fStyleMap[mskListMarker]);
      ParseParagraphInline(lContent, mskBlockquote, False);
      Continue;
    end;

    LeadSpaces := 0;
    while (LeadSpaces < Length(RawLine)) and (RawLine[LeadSpaces + 1] = ' ') do
      Inc(LeadSpaces);
    IndentLevel := LeadSpaces div 2;

    if (Length(Trimmed) >= 2) and CharInSet(Trimmed[1], ['-', '*', '+']) and (Trimmed[2] = ' ') then
    begin
      _FlushParagraph(ParagraphBuf);
      lContent := Copy(Trimmed, 3, Length(Trimmed));
      Prefix := StringOfChar(' ', 2 + IndentLevel * 3) + '* ';
      fTarget.AddFromNewLine(Prefix, fStyleMap[mskListMarker]);
      ParseParagraphInline(lContent, mskNormal, False);
      Continue;
    end;

    if _IsOrderedListItem(Trimmed, Prefix, lContent) then
    begin
      _FlushParagraph(ParagraphBuf);
      DotPos := IndentLevel * 3;
      fTarget.AddFromNewLine(StringOfChar(' ', 2 + DotPos) + Prefix, fStyleMap[mskListMarker]);
      ParseParagraphInline(lContent, mskNormal, False);
      Continue;
    end;

    if ParagraphBuf = '' then
      ParagraphBuf := Trimmed
    else
      ParagraphBuf := ParagraphBuf + ' ' + Trimmed;
  end;

  _FlushParagraph(ParagraphBuf);
end;

procedure TMarkdownParserEngine.ParseCellInline(const aCell: TRVTableCell; const aCellText: string; const aDefaultStyle: TMarkdownStyleKind);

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
      Inc(i, 2);
      Continue;
    end;

    if aCellText[i] = '`' then
    begin
      lCloseTick := i + 1;
      while (lCloseTick <= lLength) and (aCellText[lCloseTick] <> '`') do
        Inc(lCloseTick);

      if lCloseTick <= lLength then
      begin
        _FlushCellBuffer(lBuffer, lBold, lItalic, lStrike);
        aCell.AddText(Copy(aCellText, i + 1, lCloseTick - i - 1), fStyleMap[mskInlineCode]);
        i := lCloseTick + 1;
        Continue;
      end;
    end;

    if (i < lLength) and (aCellText[i] = '~') and (aCellText[i + 1] = '~') then
    begin
      _FlushCellBuffer(lBuffer, lBold, lItalic, lStrike);
      lStrike := not lStrike;
      Inc(i, 2);
      Continue;
    end;

    if (i + 1 < lLength) and (((aCellText[i] = '*') and (aCellText[i + 1] = '*') and (aCellText[i + 2] = '*')) or
       ((aCellText[i] = '_') and (aCellText[i + 1] = '_') and (aCellText[i + 2] = '_'))) then
    begin
      _FlushCellBuffer(lBuffer, lBold, lItalic, lStrike);
      lBold := not lBold;
      lItalic := not lItalic;
      Inc(i, 3);
      Continue;
    end;

    if (i < lLength) and (((aCellText[i] = '*') and (aCellText[i + 1] = '*')) or
       ((aCellText[i] = '_') and (aCellText[i + 1] = '_'))) then
    begin
      _FlushCellBuffer(lBuffer, lBold, lItalic, lStrike);
      lBold := not lBold;
      Inc(i, 2);
      Continue;
    end;

    if (aCellText[i] = '*') or (aCellText[i] = '_') then
    begin
      _FlushCellBuffer(lBuffer, lBold, lItalic, lStrike);
      lItalic := not lItalic;
      Inc(i);
      Continue;
    end;

    lBuffer := lBuffer + aCellText[i];
    Inc(i);
  end;

  _FlushCellBuffer(lBuffer, lBold, lItalic, lStrike);
end;

function TMarkdownParserEngine.TryParseTable(var aLineIndex: Integer): Boolean;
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
  if aLineIndex + 1 >= fLines.Count then
    Exit;

  if (Pos('|', fLines[aLineIndex]) = 0) or
     (not IsTableSeparatorLine(fLines[aLineIndex + 1], Alignments)) then
    Exit;

  CellTexts := TStringList.Create;
  try
    SplitTableRow(fLines[aLineIndex], CellTexts);
    if CellTexts.Count = 0 then
      Exit;

    ColCount := Length(Alignments);
    if CellTexts.Count > ColCount then
      ColCount := CellTexts.Count;

    Table := fTarget.AddTable;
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

    Inc(aLineIndex, 2);
    while aLineIndex < fLines.Count do
    begin
      RowLine := Trim(fLines[aLineIndex]);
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

    Dec(aLineIndex);
    Result := True;
  finally
    CellTexts.Free;
  end;
end;

end.
