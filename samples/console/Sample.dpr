program Sample;

{$IF DEFINED(FPC)}
  {$MODE DELPHI}{$H+}
{$ENDIF}

{$APPTYPE CONSOLE}

uses
  {$IFDEF FPC}
  SysUtils, Classes,
  {$ELSE}
  System.SysUtils, System.Classes,
  {$ENDIF}
  Horse,
  Horse.Commons,
  Horse.DTO in '..\..\src\Horse.DTO.pas';

type
  TUsuarioDTO = class
  private
    FNome: string;
    FEmail: string;
    FIdade: Integer;
  public
    [Required('O nome é obrigatório')]
    [MinLength(3, 'O nome deve ter pelo menos 3 caracteres')]
    property Nome: string read FNome write FNome;

    [Required('O e-mail é obrigatório')]
    [Email('Formato de e-mail inválido')]
    property Email: string read FEmail write FEmail;

    [Range(18, 120, 'O usuário deve ter de 18 a 120 anos')]
    property Idade: Integer read FIdade write FIdade;
  end;

procedure Cadastrar(Req: THorseRequest; Res: THorseResponse);
var
  LUser: TUsuarioDTO;
begin
  LUser := Req.Body<TUsuarioDTO>;
  Res.Send(Format('Usuário %s (%s) de %d anos validado com sucesso!', [LUser.Nome, LUser.Email, LUser.Idade]));
end;

begin
  Writeln('Servidor ativo em http://localhost:9000');
  Writeln('Experimente enviar um POST para /usuarios com os seguintes dados:');
  Writeln('{');
  Writeln('  "Nome": "Maria",');
  Writeln('  "Email": "maria@email.com",');
  Writeln('  "Idade": 25');
  Writeln('}');

  THorse.Post('/usuarios', [THorseDTO<TUsuarioDTO>.AsMiddleware()], Cadastrar);

  THorse.Listen(9000);
end.
