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
  RichViewCoreEngine, RichViewCore, MarkdownParserEngine;

type
  TMarkdownStyleKind = MarkdownParserEngine.TMarkdownStyleKind;

  TMDLinkClickEvent = procedure(const aSender: TObject; const aUrl: string) of object;

  TMarkdownView = class(TRichView)
  private
    fInternalStyle: TRVStyle;
    fMarkdownText: TStringList;
    fLinks: TStringList;
    fAdapter: TMarkdownTargetAdapter;
    fParser: TMarkdownParserEngine;
    fStyleMap: TMDStyleMap;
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
    procedure AppendImageFromFile(const aImagePath: string);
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

type
  TVCLMarkdownAdapter = class(TMarkdownTargetAdapter)
  private
    fOwner: TMarkdownView;
  public
    constructor Create(const aOwner: TMarkdownView);

    procedure Clear; override;
    procedure AddFromNewLine(const aText: string; const aStyleNo: Integer); override;
    procedure Add(const aText: string; const aStyleNo: Integer); override;
    procedure AddBreak; override;
    function AddNamedCheckPoint(const aCpName: string): Integer; override;
    function AddTable: TRVTableItem; override;
    function GetLineCount: Integer; override;
    procedure AppendImageFromFile(const aFullImagePath: string); override;
  end;

{ TVCLMarkdownAdapter }

constructor TVCLMarkdownAdapter.Create(const aOwner: TMarkdownView);
begin
  inherited Create;
  fOwner := aOwner;
end;

procedure TVCLMarkdownAdapter.Clear;
begin
  fOwner.Clear;
end;

procedure TVCLMarkdownAdapter.AddFromNewLine(const aText: string; const aStyleNo: Integer);
begin
  fOwner.AddFromNewLine(aText, aStyleNo);
end;

procedure TVCLMarkdownAdapter.Add(const aText: string; const aStyleNo: Integer);
begin
  fOwner.Add(aText, aStyleNo);
end;

procedure TVCLMarkdownAdapter.AddBreak;
begin
  fOwner.AddBreak;
end;

function TVCLMarkdownAdapter.AddNamedCheckPoint(const aCpName: string): Integer;
begin
  Result := fOwner.AddNamedCheckPoint(aCpName);
end;

function TVCLMarkdownAdapter.AddTable: TRVTableItem;
begin
  Result := fOwner.AddTable;
end;

function TVCLMarkdownAdapter.GetLineCount: Integer;
begin
  Result := fOwner.LineCount;
end;

procedure TVCLMarkdownAdapter.AppendImageFromFile(const aFullImagePath: string);
begin
  fOwner.AppendImageFromFile(aFullImagePath);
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
  fAdapter := TVCLMarkdownAdapter.Create(Self);
  fParser := TMarkdownParserEngine.Create(fAdapter, fMarkdownText, fLinks);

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
  fParser.Free;
  fAdapter.Free;
  fLinks.Free;
  fMarkdownText.Free;
  Style := nil;
  fInternalStyle.Free;
  inherited Destroy;
end;

function TMarkdownView.GetDesignCaption: string;
begin
  Result := ClassName + ' v' + MARKDOWNVIEW_VERSION;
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

  fInternalStyle.Color := TRVColor(ColorToRGB(clWindow));
  fInternalStyle.HoverColor := TRVColor(ColorToRGB(clRed));
  fInternalStyle.SelColor := TRVColor(ColorToRGB(clHighlight));
  fInternalStyle.SelTextColor := TRVColor(ColorToRGB(clHighlightText));

  while fInternalStyle.TextStyles.Count > LAST_DEFAULT_STYLE_NO + 1 do
    fInternalStyle.DeleteTextStyle(fInternalStyle.TextStyles.Count - 1);

  fStyleMap[mskNormal]      := rvsNormal;
  fStyleMap[mskH1]          := rvsHeading;
  fStyleMap[mskH2]          := rvsSubheading;
  fStyleMap[mskBold]        := rvsKeyword;
  fStyleMap[mskLink]        := rvsJump1;
  fStyleMap[mskLinkVisited] := rvsJump2;

  for Kind := mskH3 to High(TMarkdownStyleKind) do
    fStyleMap[Kind] := fInternalStyle.AddTextStyle;

  for Kind := Low(TMarkdownStyleKind) to High(TMarkdownStyleKind) do
  begin
    Idx := fStyleMap[Kind];
    fInternalStyle.TextStyles[Idx].FontName := FontSans;
    fInternalStyle.TextStyles[Idx].Size := 10;
    fInternalStyle.TextStyles[Idx].Color := TRVColor(ColorToRGB(clWindowText));
    fInternalStyle.TextStyles[Idx].Bold := False;
    fInternalStyle.TextStyles[Idx].Italic := False;
    fInternalStyle.TextStyles[Idx].Underline := False;
    fInternalStyle.TextStyles[Idx].StrikeOut := False;

    case Kind of
      mskH1:
        begin
          fInternalStyle.TextStyles[Idx].Size := 20;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := $00222222;
        end;
      mskH2:
        begin
          fInternalStyle.TextStyles[Idx].Size := 16;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := $00333333;
        end;
      mskH3:
        begin
          fInternalStyle.TextStyles[Idx].Size := 13;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := $00333333;
        end;
      mskH4:
        begin
          fInternalStyle.TextStyles[Idx].Size := 11;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := $00444444;
        end;
      mskH5:
        begin
          fInternalStyle.TextStyles[Idx].Size := 10;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := $00555555;
        end;
      mskH6:
        begin
          fInternalStyle.TextStyles[Idx].Size := 10;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Italic := True;
          fInternalStyle.TextStyles[Idx].Color := TRVColor(ColorToRGB(clGrayText));
        end;
      mskBold:
        fInternalStyle.TextStyles[Idx].Bold := True;
      mskItalic:
        fInternalStyle.TextStyles[Idx].Italic := True;
      mskBoldItalic:
        begin
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Italic := True;
        end;
      mskStrikeOut:
        begin
          fInternalStyle.TextStyles[Idx].StrikeOut := True;
          fInternalStyle.TextStyles[Idx].Color := TRVColor(ColorToRGB(clGrayText));
        end;
      mskInlineCode:
        begin
          fInternalStyle.TextStyles[Idx].FontName := FontMono;
          fInternalStyle.TextStyles[Idx].Size := 10;
          fInternalStyle.TextStyles[Idx].Color := $002B2BC7;
        end;
      mskCodeBlock:
        begin
          fInternalStyle.TextStyles[Idx].FontName := FontMono;
          fInternalStyle.TextStyles[Idx].Size := 9;
          fInternalStyle.TextStyles[Idx].Color := $00664411;
        end;
      mskBlockquote:
        begin
          fInternalStyle.TextStyles[Idx].Italic := True;
          fInternalStyle.TextStyles[Idx].Color := TRVColor(ColorToRGB(clGrayText));
        end;
      mskListMarker:
        begin
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := TRVColor(ColorToRGB(clNavy));
        end;
      mskLink:
        begin
          fInternalStyle.TextStyles[Idx].Underline := True;
          fInternalStyle.TextStyles[Idx].Color := $00CC6600;
        end;
      mskLinkVisited:
        begin
          fInternalStyle.TextStyles[Idx].Underline := True;
          fInternalStyle.TextStyles[Idx].Color := TRVColor(ColorToRGB(clPurple));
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
  fParser.Parse(fStyleMap, fBasePath);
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

procedure TMarkdownView.AppendImageFromFile(const aImagePath: string);
var
  lFullPath: string;
  lPicture: TPicture;
  lSourceBitmap, lBitmap: TBitmap;
  lTargetWidth, lTargetHeight, lMaxWidth: Integer;
begin
  lFullPath := fParser.ResolveImagePath(aImagePath);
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

end.