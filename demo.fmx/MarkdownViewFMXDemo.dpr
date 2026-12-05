program MarkdownViewFMXDemo;

uses
  System.StartUpCopy,
  FMX.Forms,
  RichViewCoreEngine in '..\..\TRichView\src\RichViewCoreEngine.pas',
  RichViewCoreFMX in '..\..\TRichView\src\RichViewCoreFMX.pas',
  MarkdownParserEngine in '..\src\MarkdownParserEngine.pas',
  MarkdownViewFMX in '..\src\MarkdownViewFMX.pas',
  ufrmMainFMX in 'ufrmMainFMX.pas' {frmMainFMX};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TfrmMainFMX, frmMainFMX);
  Application.Run;
end.