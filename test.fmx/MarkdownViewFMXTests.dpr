program MarkdownViewFMXTests;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  FMX.Forms,
  DUnitX.Loggers.Console,
  DUnitX.Loggers.Xml.NUnit,
  DUnitX.TestFramework,
  RichViewCoreEngine in '..\..\TRichView\src\RichViewCoreEngine.pas',
  RichViewCoreFMX in '..\..\TRichView\src\RichViewCoreFMX.pas',
  MarkdownParserEngine in '..\src\MarkdownParserEngine.pas',
  MarkdownViewFMX in '..\src\MarkdownViewFMX.pas',
  uTestMarkdownViewFMX in 'uTestMarkdownViewFMX.pas';

var
  lRunner: ITestRunner;
  lResults: IRunResults;
  lLogger: ITestLogger;
  lNUnitLogger: ITestLogger;
begin
  Application.Initialize;
  try
    TDUnitX.CheckCommandLine;
    lRunner := TDUnitX.CreateRunner;
    lRunner.UseRTTI := True;
    lLogger := TDUnitXConsoleLogger.Create(True);
    lRunner.AddLogger(lLogger);
    lNUnitLogger := TDUnitXXMLNUnitFileLogger.Create(TDUnitX.Options.XMLOutputFile);
    lRunner.AddLogger(lNUnitLogger);
    lRunner.FailsOnNoAsserts := False;

    lResults := lRunner.Execute;
    if not lResults.AllPassed then
      System.ExitCode := 1;

    Writeln;
    Write('Done.. press <Enter> key to quit.');
    Readln;
  except
    on E: Exception do
      System.Writeln(E.ClassName, ': ', E.Message);
  end;
end.