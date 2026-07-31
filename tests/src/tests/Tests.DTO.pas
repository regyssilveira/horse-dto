unit Tests.DTO;

{$IF DEFINED(FPC)}
  {$MODE DELPHI}{$H+}
{$ENDIF}

interface

uses
  DUnitX.TestFramework, Horse, Horse.Commons, Horse.DTO, Horse.Callback,
  {$IF DEFINED(FPC)}
    SysUtils, Classes, fpjson, jsonparser, fphttpclient, RTTI, Generics.Collections;
  {$ELSE}
    System.SysUtils, System.Classes, System.JSON, System.Net.HttpClient, System.Rtti, System.Generics.Collections;
  {$ENDIF}

type
  // Validador customizado para testes
  TTestCustomValidator = class(TInterfacedObject, IHorseDTOValidator)
  public
    function Validate(const AValue: TValue; out AErrorMessage: string): Boolean;
  end;

  // DTO aninhado para testes
  TEnderecoDTO = class
  private
    FRua: string;
    FNumero: Integer;
  public
    [Required('A rua é obrigatória')]
    property Rua: string read FRua write FRua;

    [Range(1, 9999, 'Número inválido')]
    property Numero: Integer read FNumero write FNumero;
  end;

  // DTO principal para testes
  TUsuarioDTO = class
  private
    FNome: string;
    FEmail: string;
    FIdade: Integer;
    FDataNascimento: TDateTime;
    FAtivo: Boolean;
    FEndereco: TEnderecoDTO;
  public
    [Required('O nome é obrigatório')]
    [MinLength(3, 'O nome deve ter no mínimo 3 caracteres')]
    property Nome: string read FNome write FNome;

    [Required('O e-mail é obrigatório')]
    [Email('E-mail em formato incorreto')]
    property Email: string read FEmail write FEmail;

    [Range(18, 120, 'Idade deve ser de 18 a 120 anos')]
    property Idade: Integer read FIdade write FIdade;

    property DataNascimento: TDateTime read FDataNascimento write FDataNascimento;
    property Ativo: Boolean read FAtivo write FAtivo;

    // Objeto aninhado (Nested DTO)
    property Endereco: TEnderecoDTO read FEndereco write FEndereco;

    destructor Destroy; override;
  end;

  // DTO com validador customizado
  TCustomValidatorDTO = class
  private
    FValor: string;
  public
    [CustomValidator(TTestCustomValidator, 'Valor deve ser TESTE')]
    property Valor: string read FValor write FValor;
  end;

  [TestFixture]
  TTestHorseDTO = class
  private
    const TEST_PORT = 9998;
  public
    [Test]
    procedure TestSuccessfulValidationAndBinding;

    [Test]
    procedure TestRequiredValidationFailure;

    [Test]
    procedure TestEmailValidationFailure;

    [Test]
    procedure TestRangeValidationFailure;

    [Test]
    procedure TestNestedDTOValidationFailure;

    [Test]
    procedure TestCustomValidatorSuccess;

    [Test]
    procedure TestCustomValidatorFailure;

    [Test]
    procedure TestMiddlewareIntegrationSuccess;

    [Test]
    procedure TestMiddlewareIntegrationFailure;
  end;

implementation

{ TTestCustomValidator }

function TTestCustomValidator.Validate(const AValue: TValue; out AErrorMessage: string): Boolean;
begin
  Result := SameText(AValue.AsString, 'TESTE');
  if not Result then
    AErrorMessage := 'Valor deve ser TESTE';
end;

{ TUsuarioDTO }

destructor TUsuarioDTO.Destroy;
begin
  if Assigned(FEndereco) then
    FEndereco.Free;
  inherited;
end;

// Helper para criar requests mockados nativamente
function CreateMockRequest(const AJSONContent: string; const AMethod: string = 'POST'): THorseRequest;
var
  LJSON: {$IF DEFINED(FPC)}TJSONData{$ELSE}TJSONValue{$ENDIF};
begin
  Result := THorseRequest.Create(nil);
  
  {$IF DEFINED(FPC)}
  LJSON := GetJSON(AJSONContent);
  {$ELSE}
  LJSON := TJSONObject.ParseJSONValue(AJSONContent);
  {$ENDIF}
  if Assigned(LJSON) then
    Result.Body(LJSON); // O THorseRequest assume a posse do JSON e libera no Destroy
end;

{ TTestHorseDTO }

procedure TTestHorseDTO.TestSuccessfulValidationAndBinding;
var
  LReq: THorseRequest;
  LUser: TUsuarioDTO;
  LJSON: TJSONObject;
  LEndJSON: TJSONObject;
begin
  LJSON := TJSONObject.Create;
  try
    {$IF DEFINED(FPC)}
    LJSON.Add('Nome', 'Maria');
    LJSON.Add('Email', 'maria@email.com');
    LJSON.Add('Idade', 25);
    LJSON.Add('Ativo', True);
    LJSON.Add('DataNascimento', '1999-05-15T00:00:00.000Z');
    
    LEndJSON := TJSONObject.Create;
    LEndJSON.Add('Rua', 'Av Central');
    LEndJSON.Add('Numero', 100);
    LJSON.Add('Endereco', LEndJSON);
    
    LReq := CreateMockRequest(LJSON.AsJSON);
    {$ELSE}
    LJSON.AddPair('Nome', 'Maria');
    LJSON.AddPair('Email', 'maria@email.com');
    LJSON.AddPair('Idade', TJSONNumber.Create(25));
    LJSON.AddPair('Ativo', TJSONBool.Create(True));
    LJSON.AddPair('DataNascimento', '1999-05-15T00:00:00.000Z');
    
    LEndJSON := TJSONObject.Create;
    LEndJSON.AddPair('Rua', 'Av Central');
    LEndJSON.AddPair('Numero', TJSONNumber.Create(100));
    LJSON.AddPair('Endereco', LEndJSON);

    LReq := CreateMockRequest(LJSON.ToJSON);
    {$ENDIF}
    try
      LUser := THorseDTO<TUsuarioDTO>.BindAndValidate(LReq);
      try
        Assert.IsNotNull(LUser);
        Assert.AreEqual('Maria', LUser.Nome);
        Assert.AreEqual('maria@email.com', LUser.Email);
        Assert.AreEqual(25, LUser.Idade);
        Assert.IsTrue(LUser.Ativo);
        Assert.IsNotNull(LUser.Endereco);
        Assert.AreEqual('Av Central', LUser.Endereco.Rua);
        Assert.AreEqual(100, LUser.Endereco.Numero);
      finally
        LUser.Free;
      end;
    finally
      LReq.Free;
    end;
  finally
    LJSON.Free;
  end;
end;

procedure TTestHorseDTO.TestRequiredValidationFailure;
var
  LReq: THorseRequest;
  LJSON: TJSONObject;
  LRaised: Boolean;
begin
  LJSON := TJSONObject.Create;
  try
    {$IF DEFINED(FPC)}
    LJSON.Add('Nome', '');
    LJSON.Add('Email', 'joao@email.com');
    LJSON.Add('Idade', 30);
    LReq := CreateMockRequest(LJSON.AsJSON);
    {$ELSE}
    LJSON.AddPair('Nome', '');
    LJSON.AddPair('Email', 'joao@email.com');
    LJSON.AddPair('Idade', TJSONNumber.Create(30));
    LReq := CreateMockRequest(LJSON.ToJSON);
    {$ENDIF}
    try
      LRaised := False;
      try
        THorseDTO<TUsuarioDTO>.BindAndValidate(LReq);
      except
        on EHorseDTOValidationError do
          LRaised := True;
      end;
      Assert.IsTrue(LRaised, 'A validação obrigatória deve gerar EHorseDTOValidationError');
    finally
      LReq.Free;
    end;
  finally
    LJSON.Free;
  end;
end;

procedure TTestHorseDTO.TestEmailValidationFailure;
var
  LReq: THorseRequest;
  LJSON: TJSONObject;
begin
  LJSON := TJSONObject.Create;
  try
    {$IF DEFINED(FPC)}
    LJSON.Add('Nome', 'Carlos');
    LJSON.Add('Email', 'email_invalido');
    LJSON.Add('Idade', 30);
    LReq := CreateMockRequest(LJSON.AsJSON);
    {$ELSE}
    LJSON.AddPair('Nome', 'Carlos');
    LJSON.AddPair('Email', 'email_invalido');
    LJSON.AddPair('Idade', TJSONNumber.Create(30));
    LReq := CreateMockRequest(LJSON.ToJSON);
    {$ENDIF}
    try
      try
        THorseDTO<TUsuarioDTO>.BindAndValidate(LReq);
        Assert.Fail('Deveria ter lançado erro de validação');
      except
        on E: EHorseDTOValidationError do
        begin
          Assert.AreEqual(1, Length(E.Errors));
          Assert.AreEqual('Email', E.Errors[0].Field);
          Assert.AreEqual('E-mail em formato incorreto', E.Errors[0].Message);
        end;
      end;
    finally
      LReq.Free;
    end;
  finally
    LJSON.Free;
  end;
end;

procedure TTestHorseDTO.TestRangeValidationFailure;
var
  LReq: THorseRequest;
  LJSON: TJSONObject;
begin
  LJSON := TJSONObject.Create;
  try
    {$IF DEFINED(FPC)}
    LJSON.Add('Nome', 'Carlos');
    LJSON.Add('Email', 'carlos@email.com');
    LJSON.Add('Idade', 15);
    LReq := CreateMockRequest(LJSON.AsJSON);
    {$ELSE}
    LJSON.AddPair('Nome', 'Carlos');
    LJSON.AddPair('Email', 'carlos@email.com');
    LJSON.AddPair('Idade', TJSONNumber.Create(15));
    LReq := CreateMockRequest(LJSON.ToJSON);
    {$ENDIF}
    try
      try
        THorseDTO<TUsuarioDTO>.BindAndValidate(LReq);
        Assert.Fail('Deveria ter lançado erro de validação');
      except
        on E: EHorseDTOValidationError do
        begin
          Assert.AreEqual(1, Length(E.Errors));
          Assert.AreEqual('Idade', E.Errors[0].Field);
        end;
      end;
    finally
      LReq.Free;
    end;
  finally
    LJSON.Free;
  end;
end;

procedure TTestHorseDTO.TestNestedDTOValidationFailure;
var
  LReq: THorseRequest;
  LJSON: TJSONObject;
  LEndJSON: TJSONObject;
begin
  LJSON := TJSONObject.Create;
  try
    {$IF DEFINED(FPC)}
    LJSON.Add('Nome', 'Carlos');
    LJSON.Add('Email', 'carlos@email.com');
    LJSON.Add('Idade', 22);
    
    LEndJSON := TJSONObject.Create;
    LEndJSON.Add('Rua', 'Av Principal');
    LEndJSON.Add('Numero', 0);
    LJSON.Add('Endereco', LEndJSON);

    LReq := CreateMockRequest(LJSON.AsJSON);
    {$ELSE}
    LJSON.AddPair('Nome', 'Carlos');
    LJSON.AddPair('Email', 'carlos@email.com');
    LJSON.AddPair('Idade', TJSONNumber.Create(22));
    
    LEndJSON := TJSONObject.Create;
    LEndJSON.AddPair('Rua', 'Av Principal');
    LEndJSON.AddPair('Numero', TJSONNumber.Create(0));
    LJSON.AddPair('Endereco', LEndJSON);

    LReq := CreateMockRequest(LJSON.ToJSON);
    {$ENDIF}
    try
      try
        THorseDTO<TUsuarioDTO>.BindAndValidate(LReq);
        Assert.Fail('Deveria ter lançado erro de validação do endereço');
      except
        on E: EHorseDTOValidationError do
        begin
          Assert.AreEqual(1, Length(E.Errors));
          Assert.AreEqual('Endereco.Numero', E.Errors[0].Field);
          Assert.AreEqual('Número inválido', E.Errors[0].Message);
        end;
      end;
    finally
      LReq.Free;
    end;
  finally
    LJSON.Free;
  end;
end;

procedure TTestHorseDTO.TestCustomValidatorSuccess;
var
  LReq: THorseRequest;
  LJSON: TJSONObject;
  LObj: TCustomValidatorDTO;
begin
  LJSON := TJSONObject.Create;
  try
    {$IF DEFINED(FPC)}
    LJSON.Add('Valor', 'TESTE');
    LReq := CreateMockRequest(LJSON.AsJSON);
    {$ELSE}
    LJSON.AddPair('Valor', 'TESTE');
    LReq := CreateMockRequest(LJSON.ToJSON);
    {$ENDIF}
    try
      LObj := THorseDTO<TCustomValidatorDTO>.BindAndValidate(LReq);
      try
        Assert.AreEqual('TESTE', LObj.Valor);
      finally
        LObj.Free;
      end;
    finally
      LReq.Free;
    end;
  finally
    LJSON.Free;
  end;
end;

procedure TTestHorseDTO.TestCustomValidatorFailure;
var
  LReq: THorseRequest;
  LJSON: TJSONObject;
begin
  LJSON := TJSONObject.Create;
  try
    {$IF DEFINED(FPC)}
    LJSON.Add('Valor', 'OUTRO');
    LReq := CreateMockRequest(LJSON.AsJSON);
    {$ELSE}
    LJSON.AddPair('Valor', 'OUTRO');
    LReq := CreateMockRequest(LJSON.ToJSON);
    {$ENDIF}
    try
      try
        THorseDTO<TCustomValidatorDTO>.BindAndValidate(LReq);
        Assert.Fail('Deveria falhar na validação customizada');
      except
        on E: EHorseDTOValidationError do
        begin
          Assert.AreEqual('Valor', E.Errors[0].Field);
          Assert.AreEqual('Valor deve ser TESTE', E.Errors[0].Message);
        end;
      end;
    finally
      LReq.Free;
    end;
  finally
    LJSON.Free;
  end;
end;

procedure TTestHorseDTO.TestMiddlewareIntegrationSuccess;
var
  {$IF DEFINED(FPC)}
  LClient: TFPHTTPClient;
  {$ELSE}
  LClient: THTTPClient;
  LHttpResponse: IHTTPResponse;
  {$ENDIF}
  LRes: string;
  LStatusCode: Integer;
  LServerThread: TThread;
  LBody: TJSONObject;
  LBodyStream: TStringStream;
  LCallback: THorseCallbackRequestResponse;
  LMiddlewares: TArray<THorseCallback>;
begin
  SetLength(LMiddlewares, 1);
  LMiddlewares[0] := THorseDTO<TUsuarioDTO>.AsMiddleware();

  LCallback :=
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LUser: TUsuarioDTO;
      LMsgStr: string;
    begin
      LUser := Req.Body<TUsuarioDTO>;
      LMsgStr := 'OK:' + LUser.Nome;
      Res.Send(LMsgStr);
    end;

  THorse.Use('/test-dto-ok', LMiddlewares);
  THorse.Post('/test-dto-ok', LCallback);

  LServerThread := TThread.CreateAnonymousThread(
    procedure
    begin
      THorse.Listen(TEST_PORT);
    end);
  LServerThread.FreeOnTerminate := False;
  LServerThread.Start;

  TThread.Sleep(500);

  LBody := TJSONObject.Create;
  try
    {$IF DEFINED(FPC)}
    LBody.Add('Nome', 'Lucas');
    LBody.Add('Email', 'lucas@email.com');
    LBody.Add('Idade', 30);
    
    LClient := TFPHTTPClient.Create(nil);
    LBodyStream := TStringStream.Create(LBody.AsJSON, TEncoding.UTF8);
    {$ELSE}
    LBody.AddPair('Nome', 'Lucas');
    LBody.AddPair('Email', 'lucas@email.com');
    LBody.AddPair('Idade', TJSONNumber.Create(30));
    
    LClient := THTTPClient.Create;
    LBodyStream := TStringStream.Create(LBody.ToJSON, TEncoding.UTF8);
    {$ENDIF}
    try
      {$IF DEFINED(FPC)}
      LClient.AddHeader('Content-Type', 'application/json');
      LClient.RequestBody := LBodyStream;
      LRes := LClient.Post(Format('http://localhost:%d/test-dto-ok', [TEST_PORT]));
      LStatusCode := LClient.ResponseStatusCode;
      {$ELSE}
      LClient.ContentType := 'application/json';
      LHttpResponse := LClient.Post(Format('http://localhost:%d/test-dto-ok', [TEST_PORT]), LBodyStream);
      LRes := LHttpResponse.ContentAsString;
      LStatusCode := LHttpResponse.StatusCode;
      {$ENDIF}
      
      Assert.AreEqual(200, LStatusCode);
      Assert.AreEqual('OK:Lucas', LRes);
    finally
      LBodyStream.Free;
      LClient.Free;
    end;
  finally
    LBody.Free;
    THorse.StopListen;
    LServerThread.WaitFor;
    LServerThread.Free;
  end;
end;

procedure TTestHorseDTO.TestMiddlewareIntegrationFailure;
var
  {$IF DEFINED(FPC)}
  LClient: TFPHTTPClient;
  {$ELSE}
  LClient: THTTPClient;
  LHttpResponse: IHTTPResponse;
  {$ENDIF}
  LRes: string;
  LStatusCode: Integer;
  LServerThread: TThread;
  LBody: TJSONObject;
  LBodyStream: TStringStream;
  LJSONRes: TJSONObject;
  LErrorsArray: TJSONArray;
  LErrItem: TJSONObject;
  LFieldsFound: string;
  I: Integer;
  LCallback: THorseCallbackRequestResponse;
  LMiddlewares: TArray<THorseCallback>;
  LErrorVal, LErrorsVal: TJSONValue;
begin
  SetLength(LMiddlewares, 1);
  LMiddlewares[0] := THorseDTO<TUsuarioDTO>.AsMiddleware();

  LCallback :=
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      Res.Send('Nao deve chegar aqui');
    end;

  THorse.Use('/test-dto-fail', LMiddlewares);
  THorse.Post('/test-dto-fail', LCallback);

  LServerThread := TThread.CreateAnonymousThread(
    procedure
    begin
      THorse.Listen(TEST_PORT);
    end);
  LServerThread.FreeOnTerminate := False;
  LServerThread.Start;

  TThread.Sleep(500);

  LBody := TJSONObject.Create;
  try
    {$IF DEFINED(FPC)}
    LBody.Add('Nome', 'Lu');
    LBody.Add('Email', 'invalido');
    LBody.Add('Idade', 15);
    
    LClient := TFPHTTPClient.Create(nil);
    LBodyStream := TStringStream.Create(LBody.AsJSON, TEncoding.UTF8);
    {$ELSE}
    LBody.AddPair('Nome', 'Lu');
    LBody.AddPair('Email', 'invalido');
    LBody.AddPair('Idade', TJSONNumber.Create(15));
    
    LClient := THTTPClient.Create;
    LBodyStream := TStringStream.Create(LBody.ToJSON, TEncoding.UTF8);
    {$ENDIF}
    try
      {$IF DEFINED(FPC)}
      LClient.AddHeader('Content-Type', 'application/json');
      LClient.RequestBody := LBodyStream;
      try
        LRes := LClient.Post(Format('http://localhost:%d/test-dto-fail', [TEST_PORT]));
      except
        // fphttpclient lança exceção para status >= 400
      end;
      LRes := LClient.ResponseContent;
      LStatusCode := LClient.ResponseStatusCode;
      {$ELSE}
      LClient.ContentType := 'application/json';
      LHttpResponse := LClient.Post(Format('http://localhost:%d/test-dto-fail', [TEST_PORT]), LBodyStream);
      LRes := LHttpResponse.ContentAsString;
      System.Writeln('RECEIVED RESPONSE: ', LRes);
      LStatusCode := LHttpResponse.StatusCode;
      {$ENDIF}
      
      Assert.AreEqual(400, LStatusCode);
      
      {$IF DEFINED(FPC)}
      LJSONRes := GetJSON(LRes) as TJSONObject;
      try
        Assert.IsNotNull(LJSONRes);
        Assert.AreEqual('Erro de validação de DTO', LJSONRes.Find('error').AsString);
        
        LErrorsArray := LJSONRes.Find('errors') as TJSONArray;
        Assert.IsNotNull(LErrorsArray);
        Assert.AreEqual(3, LErrorsArray.Count);
        
        LFieldsFound := '';
        for I := 0 to LErrorsArray.Count - 1 do
        begin
          LErrItem := LErrorsArray.Items[I] as TJSONObject;
          LFieldsFound := LFieldsFound + ',' + LErrItem.Find('field').AsString;
        end;
        
        Assert.IsTrue(Pos('Nome', LFieldsFound) > 0);
        Assert.IsTrue(Pos('Email', LFieldsFound) > 0);
        Assert.IsTrue(Pos('Idade', LFieldsFound) > 0);
      finally
        LJSONRes.Free;
      end;
      {$ELSE}
      LJSONRes := TJSONObject.ParseJSONValue(LRes) as TJSONObject;
      try
        Assert.IsNotNull(LJSONRes, 'LJSONRes não deve ser nulo (falha no parse)');
        LErrorVal := LJSONRes.GetValue('error');
        Assert.IsNotNull(LErrorVal, 'Campo "error" não encontrado no JSON');
        Assert.AreEqual('Erro de validação de DTO', LErrorVal.Value);
        
        LErrorsVal := LJSONRes.GetValue('errors');
        Assert.IsNotNull(LErrorsVal, 'Campo "errors" não encontrado no JSON');
        LErrorsArray := LErrorsVal as TJSONArray;
        Assert.AreEqual(3, LErrorsArray.Count);
        
        LFieldsFound := '';
        for I := 0 to LErrorsArray.Count - 1 do
        begin
          LErrItem := LErrorsArray.Items[I] as TJSONObject;
          LFieldsFound := LFieldsFound + ',' + LErrItem.GetValue('field').Value;
        end;
        
        Assert.IsTrue(Pos('Nome', LFieldsFound) > 0);
        Assert.IsTrue(Pos('Email', LFieldsFound) > 0);
        Assert.IsTrue(Pos('Idade', LFieldsFound) > 0);
      finally
        LJSONRes.Free;
      end;
      {$ENDIF}
    finally
      LBodyStream.Free;
      LClient.Free;
    end;
  finally
    LBody.Free;
    THorse.StopListen;
    LServerThread.WaitFor;
    LServerThread.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTestHorseDTO);

end.
