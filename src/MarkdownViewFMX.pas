unit MarkdownViewFMX;

{$I sgmVersions.inc}

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes,
  FMX.Types, FMX.Graphics,
  RichViewCoreEngine, RichViewCoreFMX, MarkdownParserEngine;

type
  TMarkdownStyleKind = MarkdownParserEngine.TMarkdownStyleKind;

  TMDLinkClickEvent = procedure(const aSender: TObject; const aUrl: string) of object;

  TMarkdownViewFMX = class(TRichViewFMX)
  private
    fInternalStyle: TRVStyleFMX;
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

    procedure InternalJump(const aSender: TRichViewFMX; const aId: Integer);
    procedure InternalURLNeeded(const aSender: TRichViewFMX; const aId: Integer; var aUrl: string);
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

    property InternalStyle: TRVStyleFMX read fInternalStyle;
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
  Math;

type
  TFMXMarkdownAdapter = class(TMarkdownTargetAdapter)
  private
    fOwner: TMarkdownViewFMX;
  public
    constructor Create(const aOwner: TMarkdownViewFMX);

    procedure Clear; override;
    procedure AddFromNewLine(const aText: string; const aStyleNo: Integer); override;
    procedure Add(const aText: string; const aStyleNo: Integer); override;
    procedure AddBreak; override;
    function AddNamedCheckPoint(const aCpName: string): Integer; override;
    function AddTable: TRVTableItem; override;
    function GetLineCount: Integer; override;
    procedure AppendImageFromFile(const aFullImagePath: string); override;
  end;

{ TFMXMarkdownAdapter }

constructor TFMXMarkdownAdapter.Create(const aOwner: TMarkdownViewFMX);
begin
  inherited Create;
  fOwner := aOwner;
end;

procedure TFMXMarkdownAdapter.Clear;
begin
  fOwner.Clear;
end;

procedure TFMXMarkdownAdapter.AddFromNewLine(const aText: string; const aStyleNo: Integer);
begin
  fOwner.AddFromNewLine(aText, aStyleNo);
end;

procedure TFMXMarkdownAdapter.Add(const aText: string; const aStyleNo: Integer);
begin
  fOwner.Add(aText, aStyleNo);
end;

procedure TFMXMarkdownAdapter.AddBreak;
begin
  fOwner.AddBreak;
end;

function TFMXMarkdownAdapter.AddNamedCheckPoint(const aCpName: string): Integer;
begin
  Result := fOwner.AddNamedCheckPoint(aCpName);
end;

function TFMXMarkdownAdapter.AddTable: TRVTableItem;
begin
  Result := fOwner.AddTable;
end;

function TFMXMarkdownAdapter.GetLineCount: Integer;
begin
  Result := fOwner.LineCount;
end;

procedure TFMXMarkdownAdapter.AppendImageFromFile(const aFullImagePath: string);
begin
  fOwner.AppendImageFromFile(aFullImagePath);
end;

{ TMarkdownViewFMX }

constructor TMarkdownViewFMX.Create(aOwner: TComponent);
begin
  inherited Create(aOwner);

  fInternalStyle := TRVStyleFMX.Create(nil);
  Style := fInternalStyle;
  InitDefaultMarkdownStyles;

  fMarkdownText := TStringList.Create;
  fMarkdownText.OnChange := OnMarkdownStringsChange;

  fLinks := TStringList.Create;
  fAdapter := TFMXMarkdownAdapter.Create(Self);
  fParser := TMarkdownParserEngine.Create(fAdapter, fMarkdownText, fLinks);

  fAutoFormat := True;
  LeftMargin := 12;
  RightMargin := 12;

  OnJump := InternalJump;
  OnURLNeeded := InternalURLNeeded;
end;

destructor TMarkdownViewFMX.Destroy;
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

function TMarkdownViewFMX.GetDesignCaption: string;
begin
  Result := ClassName + ' FMX v' + MARKDOWNVIEW_VERSION;
end;

procedure TMarkdownViewFMX.InitDefaultMarkdownStyles;
var
  Kind: TMarkdownStyleKind;
  Idx: Integer;
  FontSans, FontMono: string;
begin
  {$IFDEF MSWINDOWS}
  FontSans := 'Segoe UI';
  FontMono := 'Consolas';
  {$ELSE}
    {$IFDEF MACOS}
    FontSans := 'Helvetica Neue';
    FontMono := 'Menlo';
    {$ELSE}
    FontSans := 'Roboto';
    FontMono := 'Droid Sans Mono';
    {$ENDIF}
  {$ENDIF}

  fInternalStyle.Color := AlphaColorToRVColor(TAlphaColorRec.White);
  fInternalStyle.HoverColor := AlphaColorToRVColor(TAlphaColorRec.Crimson);
  fInternalStyle.SelColor := AlphaColorToRVColor($FF3399FF);
  fInternalStyle.SelTextColor := AlphaColorToRVColor(TAlphaColorRec.White);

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
    fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor($FF1E1E1E);
    fInternalStyle.TextStyles[Idx].Bold := False;
    fInternalStyle.TextStyles[Idx].Italic := False;
    fInternalStyle.TextStyles[Idx].Underline := False;
    fInternalStyle.TextStyles[Idx].StrikeOut := False;

    case Kind of
      mskH1:
        begin
          fInternalStyle.TextStyles[Idx].Size := 20;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor($FF222222);
        end;
      mskH2:
        begin
          fInternalStyle.TextStyles[Idx].Size := 16;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor($FF333333);
        end;
      mskH3:
        begin
          fInternalStyle.TextStyles[Idx].Size := 13;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor($FF333333);
        end;
      mskH4:
        begin
          fInternalStyle.TextStyles[Idx].Size := 11;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor($FF444444);
        end;
      mskH5:
        begin
          fInternalStyle.TextStyles[Idx].Size := 10;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor($FF555555);
        end;
      mskH6:
        begin
          fInternalStyle.TextStyles[Idx].Size := 10;
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Italic := True;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor(TAlphaColorRec.Gray);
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
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor(TAlphaColorRec.Gray);
        end;
      mskInlineCode:
        begin
          fInternalStyle.TextStyles[Idx].FontName := FontMono;
          fInternalStyle.TextStyles[Idx].Size := 10;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor($FFC72B2B);
        end;
      mskCodeBlock:
        begin
          fInternalStyle.TextStyles[Idx].FontName := FontMono;
          fInternalStyle.TextStyles[Idx].Size := 9;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor($FF114466);
        end;
      mskBlockquote:
        begin
          fInternalStyle.TextStyles[Idx].Italic := True;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor(TAlphaColorRec.Gray);
        end;
      mskListMarker:
        begin
          fInternalStyle.TextStyles[Idx].Bold := True;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor(TAlphaColorRec.Navy);
        end;
      mskLink:
        begin
          fInternalStyle.TextStyles[Idx].Underline := True;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor($FF0066CC);
        end;
      mskLinkVisited:
        begin
          fInternalStyle.TextStyles[Idx].Underline := True;
          fInternalStyle.TextStyles[Idx].Color := AlphaColorToRVColor(TAlphaColorRec.Purple);
        end;
    end;
  end;
end;

procedure TMarkdownViewFMX.ResetDefaultStyles;
begin
  InitDefaultMarkdownStyles;
  if fAutoFormat then
    Rebuild;
end;

function TMarkdownViewFMX.GetStyleIndex(const aKind: TMarkdownStyleKind): Integer;
begin
  Result := fStyleMap[aKind];
end;

function TMarkdownViewFMX.GetLinkURL(const aJumpId: Integer): string;
begin
  if (aJumpId >= 0) and (aJumpId < fLinks.Count) then
    Result := fLinks[aJumpId]
  else
    Result := '';
end;

function TMarkdownViewFMX.GetMarkdownStrings: TStrings;
begin
  Result := fMarkdownText;
end;

procedure TMarkdownViewFMX.SetMarkdownStrings(const aValue: TStrings);
begin
  fMarkdownText.Assign(aValue);
end;

function TMarkdownViewFMX.GetMarkdownSource: string;
begin
  Result := fMarkdownText.Text;
end;

procedure TMarkdownViewFMX.SetMarkdownSource(const aValue: string);
begin
  fMarkdownText.Text := aValue;
end;

procedure TMarkdownViewFMX.OnMarkdownStringsChange(aSender: TObject);
begin
  if fAutoFormat then
    Rebuild;
end;

procedure TMarkdownViewFMX.Rebuild;
begin
  fParser.Parse(fStyleMap, fBasePath);
  Format;
  Repaint;
end;

procedure TMarkdownViewFMX.LoadFromFile(const aFileName: string);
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

procedure TMarkdownViewFMX.LoadFromStream(const aStream: TStream);
begin
  fMarkdownText.LoadFromStream(aStream, TEncoding.UTF8);
end;

procedure TMarkdownViewFMX.InternalJump(const aSender: TRichViewFMX; const aId: Integer);
var
  lUrl: string;
begin
  lUrl := GetLinkURL(aId);
  if Assigned(fOnLinkClick) then
    fOnLinkClick(Self, lUrl);
end;

procedure TMarkdownViewFMX.InternalURLNeeded(const aSender: TRichViewFMX; const aId: Integer; var aUrl: string);
begin
  aUrl := GetLinkURL(aId);
end;

procedure TMarkdownViewFMX.AppendImageFromFile(const aImagePath: string);
var
  lFullPath: string;
  lSrcBitmap: TBitmap;
begin
  lFullPath := fParser.ResolveImagePath(aImagePath);
  if (lFullPath = '') or (not FileExists(lFullPath)) then
    Exit;

  lSrcBitmap := TBitmap.Create;
  try
    try
      lSrcBitmap.LoadFromFile(lFullPath);
      if not lSrcBitmap.IsEmpty then
      begin
        lSrcBitmap.BitmapScale := 1.0;
        AddPicture(lSrcBitmap, True);
        lSrcBitmap := nil;
      end;
    except
      // Игнорируем повреждённые или неподдерживаемые файлы изображений
    end;
  finally
    lSrcBitmap.Free;
  end;
end;

end.