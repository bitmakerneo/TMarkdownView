program MarkdownViewTests;

{$I ..\src\sgmVersions.inc}

uses
  Forms,
  TestFramework,
  GUITestRunner,
  TextTestRunner,
  MarkdownView in '..\src\MarkdownView.pas',
  uTestMarkdownView in 'uTestMarkdownView.pas';

begin
  Application.Initialize;
  if IsConsole then
    TextTestRunner.RunRegisteredTests
  else
    GUITestRunner.RunRegisteredTests;
end.