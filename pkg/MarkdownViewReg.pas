unit MarkdownViewReg;

interface

uses
  Classes, MarkdownView;

procedure Register;

implementation

{$R MarkdownViewIcons.res}

procedure Register;
begin
  RegisterComponents('RichView', [TMarkdownView]);
end;

end.