unit MarkdownViewFMXReg;

interface

uses
  System.Classes, MarkdownViewFMX;

procedure Register;

implementation

{$R MarkdownViewIconsFMX.res}

procedure Register;
begin
  RegisterComponents('RichView FMX', [TMarkdownViewFMX]);
end;

end.