program GenerateMarkdownViewIcons;

{$APPTYPE CONSOLE}

uses
  Windows,
  Classes,
  Graphics,
  SysUtils;

procedure GenerateMarkdownViewIconsRes(const aOutputResFileName, aSuffix: string);
const
  ICON_SIZE = 24;
  BMP_FILE_HEADER_SIZE = SizeOf(TBitmapFileHeader);
type
  TZeroBuffer = array[0..3] of Byte;

  procedure _WriteEmptyResHeader(const aStream: TStream);
  var
    lZeroPad: TZeroBuffer;
    lDWordVal: Cardinal;
  begin
    FillChar(lZeroPad, SizeOf(lZeroPad), 0);
    aStream.WriteBuffer(lZeroPad, 4);    // DataSize = 0
    lDWordVal := 32;
    aStream.WriteBuffer(lDWordVal, 4);   // HeaderSize = 32
    lDWordVal := $FFFF;
    aStream.WriteBuffer(lDWordVal, 4);   // Type = 0xFFFF0000
    aStream.WriteBuffer(lDWordVal, 4);   // Name = 0xFFFF0000
    aStream.WriteBuffer(lZeroPad, 4);    // DataVersion
    aStream.WriteBuffer(lZeroPad, 4);    // MemoryFlags + LanguageId
    aStream.WriteBuffer(lZeroPad, 4);    // Version
    aStream.WriteBuffer(lZeroPad, 4);    // Characteristics
  end;

  procedure _WriteResHeader(const aStream: TStream; const aDataSize: Cardinal; const aResName: string);
  var
    lWName: WideString;
    lHeaderSize, lNameBytes, lPadBytes: Cardinal;
    lZeroPad: TZeroBuffer;
    lWType, lWId: Word;
    lDWordVal: Cardinal;
    lWordVal: Word;
  begin
    FillChar(lZeroPad, SizeOf(lZeroPad), 0);
    lWName := UpperCase(aResName);
    lNameBytes := (Length(lWName) + 1) * SizeOf(WideChar);
    // Тип ресурса = RT_BITMAP (2), Имя = Unicode-строка
    lHeaderSize := 4 + 4 + 2 + 2 + lNameBytes;
    lPadBytes := (4 - (lHeaderSize mod 4)) mod 4;
    lHeaderSize := lHeaderSize + lPadBytes + 4 + 2 + 2 + 4 + 4;

    aStream.WriteBuffer(aDataSize, 4);
    aStream.WriteBuffer(lHeaderSize, 4);
    lWType := $FFFF;
    lWId := 2; // RT_BITMAP
    aStream.WriteBuffer(lWType, 2);
    aStream.WriteBuffer(lWId, 2);
    aStream.WriteBuffer(PWideChar(lWName)^, lNameBytes);
    if lPadBytes > 0 then
      aStream.WriteBuffer(lZeroPad, lPadBytes);

    lDWordVal := 0;
    aStream.WriteBuffer(lDWordVal, 4); // DataVersion
    lWordVal := $1030;                 // MemoryFlags (MOVEABLE | PURE | DISCARDABLE)
    aStream.WriteBuffer(lWordVal, 2);
    lWordVal := 0;                     // LanguageId
    aStream.WriteBuffer(lWordVal, 2);
    aStream.WriteBuffer(lDWordVal, 4); // Version
    aStream.WriteBuffer(lDWordVal, 4); // Characteristics
  end;

  // TMARKDOWNVIEW - скруглённая карточка с логотипом Markdown (M + стрелка вниз)
  procedure _DrawMarkdownViewIcon(const aCanvas: TCanvas);
  const
    M_COLOR = $00803010;
    ARROW_COLOR = $00CC6600;
  begin
    aCanvas.Pen.Color := clNavy;
    aCanvas.Brush.Color := clWhite;
    aCanvas.RoundRect(2, 4, 22, 20, 4, 4);

    // Буква "M" (x = 5..11, y = 7..16, симметричная, ширина 7 px)
    aCanvas.Pen.Color := M_COLOR;
    aCanvas.MoveTo(5, 16); aCanvas.LineTo(5, 7);   // левая ножка
    aCanvas.MoveTo(6, 16); aCanvas.LineTo(6, 7);
    aCanvas.Pixels[7, 9] := M_COLOR;
    aCanvas.Pixels[7, 10] := M_COLOR;
    aCanvas.Pixels[8, 10] := M_COLOR;
    aCanvas.Pixels[8, 11] := M_COLOR;
    aCanvas.Pixels[9, 9] := M_COLOR;
    aCanvas.Pixels[9, 10] := M_COLOR;
    aCanvas.MoveTo(10, 16); aCanvas.LineTo(10, 7); // правая ножка
    aCanvas.MoveTo(11, 16); aCanvas.LineTo(11, 7);

    // Стрелка вниз (ствол x = 16..17, y = 8..16; наконечник на y = 13..15)
    aCanvas.Pen.Color := ARROW_COLOR;
    aCanvas.MoveTo(16, 8);  aCanvas.LineTo(16, 16);
    aCanvas.MoveTo(17, 8);  aCanvas.LineTo(17, 16);
    aCanvas.MoveTo(14, 13); aCanvas.LineTo(20, 13); // широкая часть шляпки (5 px)
    aCanvas.MoveTo(15, 14); aCanvas.LineTo(19, 14); // средняя часть шляпки (3 px)
  end;

  procedure _SaveIconToRes(const aStream: TStream; const aClassNameUpper: string);
  var
    lBitmap: TBitmap;
    lMemStream: TMemoryStream;
    lBitmapDataSize, lPad: Cardinal;
    lZeroPad: TZeroBuffer;
  begin
    FillChar(lZeroPad, SizeOf(lZeroPad), 0);
    lBitmap := TBitmap.Create;
    try
      lBitmap.Width := ICON_SIZE;
      lBitmap.Height := ICON_SIZE;
      lBitmap.PixelFormat := pf24bit;
      // Прозрачный фон (нижний левый пиксель (0, 23) задаёт цвет маски в IDE)
      lBitmap.Canvas.Brush.Style := bsSolid;
      lBitmap.Canvas.Brush.Color := clFuchsia;
      lBitmap.Canvas.FillRect(Rect(0, 0, ICON_SIZE, ICON_SIZE));

      _DrawMarkdownViewIcon(lBitmap.Canvas);

      lMemStream := TMemoryStream.Create;
      try
        lBitmap.SaveToStream(lMemStream);
        // В формате .res после заголовка идёт BITMAPINFOHEADER + пиксели (без BITMAPFILEHEADER)
        lBitmapDataSize := lMemStream.Size - BMP_FILE_HEADER_SIZE;
        _WriteResHeader(aStream, lBitmapDataSize, aClassNameUpper);
        aStream.WriteBuffer((PAnsiChar(lMemStream.Memory) + BMP_FILE_HEADER_SIZE)^, lBitmapDataSize);

        lPad := (4 - (lBitmapDataSize mod 4)) mod 4;
        if lPad > 0 then
          aStream.WriteBuffer(lZeroPad, lPad);
      finally
        lMemStream.Free;
      end;
    finally
      lBitmap.Free;
    end;
  end;

var
  lFileStream: TFileStream;
begin
  lFileStream := TFileStream.Create(aOutputResFileName, fmCreate);
  try
    _WriteEmptyResHeader(lFileStream);
    _SaveIconToRes(lFileStream, 'TMARKDOWNVIEW' + aSuffix);
  finally
    lFileStream.Free;
  end;
end;

var
  lResFileName: string;
begin
  try
    if ParamCount >= 1 then
      lResFileName := ParamStr(1)
    else
      lResFileName := ExtractFilePath(ParamStr(0)) + 'MarkdownViewIcons.res';

    GenerateMarkdownViewIconsRes(lResFileName, ''{aSuffix});
    WriteLn('Generated: ', lResFileName);

    lResFileName := ChangeFileExt(lResFileName, ''{Extension});
    lResFileName := lResFileName + 'FMX.res';
    GenerateMarkdownViewIconsRes(lResFileName, 'FMX'{aSuffix});
    WriteLn('Generated: ', lResFileName);
  except
    on E: Exception do
    begin
      WriteLn(ErrOutput, 'Error: ', E.Message);
      ExitCode := 1;
    end;
  end;
end.

