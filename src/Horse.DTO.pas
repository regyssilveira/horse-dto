unit Horse.DTO;

{$IF DEFINED(FPC)}
  {$MODE DELPHI}{$H+}
{$ENDIF}

interface

uses
  {$IF DEFINED(FPC)}
    SysUtils, RTTI, TypInfo, Generics.Collections, fpjson, jsonparser, RegExpr, DateUtils,
  {$ELSE}
    System.SysUtils, System.Rtti, System.TypInfo, System.Generics.Collections, System.JSON, System.RegularExpressions, System.DateUtils,
  {$ENDIF}
  Horse, Horse.Commons, Horse.Exception;

type
  // Interface para validações customizadas
  IHorseDTOValidator = interface
    ['{A6C3253B-328F-4D2A-9464-EEFA7D606E88}']
    function Validate(const AValue: TValue; out AErrorMessage: string): Boolean;
  end;

  // Atributo opcional para marcação da classe DTO
  DTOAttribute = class(TCustomAttribute)
  end;

  // Atributo base de validação
  THorseDTOValidationAttribute = class(TCustomAttribute)
  private
    FErrorMessage: string;
  public
    constructor Create(const AErrorMessage: string = '');
    property ErrorMessage: string read FErrorMessage;
    function IsValid(const AValue: TValue; out AErrorMessage: string): Boolean; virtual; abstract;
  end;

  // Atributo [Required]
  RequiredAttribute = class(THorseDTOValidationAttribute)
  public
    function IsValid(const AValue: TValue; out AErrorMessage: string): Boolean; override;
  end;

  // Atributo [MinLength]
  MinLengthAttribute = class(THorseDTOValidationAttribute)
  private
    FMin: Integer;
  public
    constructor Create(AMin: Integer; const AErrorMessage: string = '');
    function IsValid(const AValue: TValue; out AErrorMessage: string): Boolean; override;
  end;

  // Atributo [MaxLength]
  MaxLengthAttribute = class(THorseDTOValidationAttribute)
  private
    FMax: Integer;
  public
    constructor Create(AMax: Integer; const AErrorMessage: string = '');
    function IsValid(const AValue: TValue; out AErrorMessage: string): Boolean; override;
  end;

  // Atributo [Range]
  RangeAttribute = class(THorseDTOValidationAttribute)
  private
    FMin: Double;
    FMax: Double;
  public
    constructor Create(const AMin, AMax: Double; const AErrorMessage: string = ''); overload;
    constructor Create(const AMin, AMax: Integer; const AErrorMessage: string = ''); overload;
    function IsValid(const AValue: TValue; out AErrorMessage: string): Boolean; override;
  end;

  // Atributo [Email]
  EmailAttribute = class(THorseDTOValidationAttribute)
  public
    function IsValid(const AValue: TValue; out AErrorMessage: string): Boolean; override;
  end;

  // Atributo [Pattern] (Regex)
  PatternAttribute = class(THorseDTOValidationAttribute)
  private
    FPattern: string;
  public
    constructor Create(const APattern: string; const AErrorMessage: string = '');
    function IsValid(const AValue: TValue; out AErrorMessage: string): Boolean; override;
  end;

  // Atributo [CustomValidator]
  CustomValidatorAttribute = class(THorseDTOValidationAttribute)
  private
    FValidatorClass: TClass;
  public
    constructor Create(AValidatorClass: TClass; const AErrorMessage: string = '');
    function IsValid(const AValue: TValue; out AErrorMessage: string): Boolean; override;
  end;

  // Detalhe de erro de validação
  THorseDTOValidationErrorDetail = record
    Field: string;
    Message: string;
  end;

  // Exceção de validação de DTO
  EHorseDTOValidationError = class(EHorseException)
  private
    FErrors: TArray<THorseDTOValidationErrorDetail>;
  public
    constructor Create(const AErrors: TArray<THorseDTOValidationErrorDetail>); reintroduce;
    function ToJSONObject: TJSONObject; override;
    property Errors: TArray<THorseDTOValidationErrorDetail> read FErrors;
  end;

  // Motor principal para Binding e Validação (Não Genérico)
  THorseDTO = class
  private
    class function TryISO8601ToDateTime(const AValue: string): TDateTime; static;
    class procedure SetPropertyValue(const AProp: TRttiProperty; const AInstance: TObject; const AValue: string; const AJSONValue: TJSONValue); static;
    class procedure BindNested(const AJSONObj: TJSONObject; const AInstance: TObject); static;
  public
    class procedure Bind(const AReq: THorseRequest; const AInstance: TObject); static;
    class procedure Validate(const AInstance: TObject); static;
  end;

  // Utilitários de DTO Genéricos
  THorseDTO<T: class, constructor> = class
  public
    class function BindAndValidate(const AReq: THorseRequest): T; static;
    class function AsMiddleware: THorseCallback; static;
  end;

implementation

// Função utilitária de Regex multiplataforma
function IsMatchRegex(const AInput, APattern: string): Boolean;
var
  {$IF DEFINED(FPC)}
  LReg: TRegExpr;
  {$ENDIF}
  LResult: Boolean;
begin
  LResult := False;
  {$IF DEFINED(FPC)}
  LReg := TRegExpr.Create(APattern);
  try
    LReg.ModifierI := True;
    LResult := LReg.Exec(AInput);
  finally
    LReg.Free;
  end;
  {$ELSE}
  LResult := TRegEx.IsMatch(AInput, APattern, [roIgnoreCase]);
  {$ENDIF}
  Result := LResult;
end;

{ THorseDTOValidationAttribute }

constructor THorseDTOValidationAttribute.Create(const AErrorMessage: string);
begin
  inherited Create;
  FErrorMessage := AErrorMessage;
end;

{ RequiredAttribute }

function RequiredAttribute.IsValid(const AValue: TValue; out AErrorMessage: string): Boolean;
begin
  AErrorMessage := ErrorMessage;
  if AErrorMessage.IsEmpty then
    AErrorMessage := 'O campo é obrigatório';

  if AValue.IsEmpty then
    Exit(False);

  case AValue.Kind of
    tkUString, tkString, tkWString, tkLString, tkChar, tkWChar:
      Result := not Trim(AValue.AsString).IsEmpty;
    tkClass:
      Result := AValue.AsObject <> nil;
    tkInterface:
      Result := AValue.AsInterface <> nil;
    else
      Result := True;
  end;
end;

{ MinLengthAttribute }

constructor MinLengthAttribute.Create(AMin: Integer; const AErrorMessage: string);
begin
  inherited Create(AErrorMessage);
  FMin := AMin;
end;

function MinLengthAttribute.IsValid(const AValue: TValue; out AErrorMessage: string): Boolean;
var
  LStr: string;
begin
  AErrorMessage := ErrorMessage;
  if AErrorMessage.IsEmpty then
    AErrorMessage := Format('O campo deve conter no mínimo %d caracteres', [FMin]);

  if AValue.IsEmpty then
    Exit(True);

  LStr := AValue.AsString;
  Result := Length(LStr) >= FMin;
end;

{ MaxLengthAttribute }

constructor MaxLengthAttribute.Create(AMax: Integer; const AErrorMessage: string);
begin
  inherited Create(AErrorMessage);
  FMax := AMax;
end;

function MaxLengthAttribute.IsValid(const AValue: TValue; out AErrorMessage: string): Boolean;
var
  LStr: string;
begin
  AErrorMessage := ErrorMessage;
  if AErrorMessage.IsEmpty then
    AErrorMessage := Format('O campo deve conter no máximo %d caracteres', [FMax]);

  if AValue.IsEmpty then
    Exit(True);

  LStr := AValue.AsString;
  Result := Length(LStr) <= FMax;
end;

{ RangeAttribute }

constructor RangeAttribute.Create(const AMin, AMax: Double; const AErrorMessage: string);
begin
  inherited Create(AErrorMessage);
  FMin := AMin;
  FMax := AMax;
end;

constructor RangeAttribute.Create(const AMin, AMax: Integer; const AErrorMessage: string);
begin
  inherited Create(AErrorMessage);
  FMin := AMin;
  FMax := AMax;
end;

function RangeAttribute.IsValid(const AValue: TValue; out AErrorMessage: string): Boolean;
var
  LNum: Double;
begin
  AErrorMessage := ErrorMessage;
  if AErrorMessage.IsEmpty then
    AErrorMessage := Format('O valor deve estar entre %s e %s', [FloatToStr(FMin), FloatToStr(FMax)]);

  if AValue.IsEmpty then
    Exit(True);

  case AValue.Kind of
    tkInteger, tkInt64:
      LNum := AValue.AsExtended;
    tkFloat:
      LNum := AValue.AsExtended;
    else
      Exit(False);
  end;
  Result := (LNum >= FMin) and (LNum <= FMax);
end;

{ EmailAttribute }

function EmailAttribute.IsValid(const AValue: TValue; out AErrorMessage: string): Boolean;
var
  LStr: string;
begin
  AErrorMessage := ErrorMessage;
  if AErrorMessage.IsEmpty then
    AErrorMessage := 'O formato do e-mail é inválido';

  if AValue.IsEmpty then
    Exit(True);

  LStr := AValue.AsString;
  Result := IsMatchRegex(LStr, '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
end;

{ PatternAttribute }

constructor PatternAttribute.Create(const APattern: string; const AErrorMessage: string);
begin
  inherited Create(AErrorMessage);
  FPattern := APattern;
end;

function PatternAttribute.IsValid(const AValue: TValue; out AErrorMessage: string): Boolean;
var
  LStr: string;
begin
  AErrorMessage := ErrorMessage;
  if AErrorMessage.IsEmpty then
    AErrorMessage := 'O valor não corresponde ao padrão esperado';

  if AValue.IsEmpty then
    Exit(True);

  LStr := AValue.AsString;
  Result := IsMatchRegex(LStr, FPattern);
end;

{ CustomValidatorAttribute }

constructor CustomValidatorAttribute.Create(AValidatorClass: TClass; const AErrorMessage: string);
begin
  inherited Create(AErrorMessage);
  FValidatorClass := AValidatorClass;
end;

function CustomValidatorAttribute.IsValid(const AValue: TValue; out AErrorMessage: string): Boolean;
var
  LContext: TRttiContext;
  LType: TRttiType;
  LMethod: TRttiMethod;
  LObj: TObject;
  LValidator: IHorseDTOValidator;
begin
  Result := True;
  AErrorMessage := ErrorMessage;
  if not Assigned(FValidatorClass) then
    Exit(True);

  LContext := TRttiContext.Create;
  try
    LType := LContext.GetType(FValidatorClass);
    if not Assigned(LType) then
      Exit(True);

    LMethod := LType.GetMethod('Create');
    if not Assigned(LMethod) then
    begin
      AErrorMessage := 'O validador customizado não possui o construtor Create padrão';
      Exit(False);
    end;

    LObj := LMethod.Invoke(FValidatorClass, []).AsObject;
    if Assigned(LObj) then
    begin
      if Supports(LObj, IHorseDTOValidator, LValidator) then
      begin
        // TInterfacedObject gerencia a vida do objeto via referência.
        // Ao atribuir ao LValidator, o contador de referências vai para 1.
        // Quando LValidator sai de escopo, o objeto é liberado automaticamente.
        Result := LValidator.Validate(AValue, AErrorMessage);
      end
      else
      begin
        AErrorMessage := 'O validador customizado não implementa IHorseDTOValidator';
        LObj.Free; // Libera manualmente apenas se não for gerenciado por interface
        Result := False;
      end;
    end;
  finally
    LContext.Free;
  end;
end;

{ EHorseDTOValidationError }

constructor EHorseDTOValidationError.Create(const AErrors: TArray<THorseDTOValidationErrorDetail>);
begin
  inherited Create;
  Error('Erro de validação de DTO');
  FErrors := AErrors;
  Status(THTTPStatus.BadRequest);
end;

function EHorseDTOValidationError.ToJSONObject: TJSONObject;
var
  LErrorsArray: TJSONArray;
  LErrObj: TJSONObject;
  LDetail: THorseDTOValidationErrorDetail;
begin
  Result := inherited ToJSONObject;
  
  LErrorsArray := TJSONArray.Create;
  for LDetail in FErrors do
  begin
    LErrObj := TJSONObject.Create;
    {$IF DEFINED(FPC)}
    LErrObj.Add('field', LDetail.Field);
    LErrObj.Add('message', LDetail.Message);
    LErrorsArray.Add(LErrObj);
    {$ELSE}
    LErrObj.AddPair('field', LDetail.Field);
    LErrObj.AddPair('message', LDetail.Message);
    LErrorsArray.AddElement(LErrObj);
    {$ENDIF}
  end;
  
  {$IF DEFINED(FPC)}
  Result.Add('errors', LErrorsArray);
  {$ELSE}
  Result.AddPair('errors', LErrorsArray);
  {$ENDIF}
end;

{ THorseDTO }

class function THorseDTO.TryISO8601ToDateTime(const AValue: string): TDateTime;
var
  LStr: string;
begin
  Result := 0;
  if AValue.IsEmpty then
    Exit;
  try
    {$IF DEFINED(FPC)}
    Result := DateUtils.ISO8601ToDateTime(AValue);
    {$ELSE}
    LStr := AValue;
    if Length(LStr) >= 10 then
    begin
      // Substitui 'T' por espaço para compatibilidade
      LStr := StringReplace(LStr, 'T', ' ', []);
      if (LStr[5] = '-') and (LStr[8] = '-') then
      begin
        LStr[5] := '/';
        LStr[8] := '/';
      end;
      // Trunca no timezone / milissegundos
      if Pos('.', LStr) > 0 then
        LStr := Copy(LStr, 1, Pos('.', LStr) - 1)
      else if Pos('+', LStr) > 0 then
        LStr := Copy(LStr, 1, Pos('+', LStr) - 1)
      else if Pos('Z', LStr) > 0 then
        LStr := Copy(LStr, 1, Pos('Z', LStr) - 1);
      
      Result := StrToDateTime(LStr);
    end
    else
      Result := StrToDateTime(AValue);
    {$ENDIF}
  except
    try
      Result := StrToDateTime(AValue);
    except
      // ignora
    end;
  end;
end;

class procedure THorseDTO.SetPropertyValue(const AProp: TRttiProperty; const AInstance: TObject; const AValue: string; const AJSONValue: TJSONValue);
var
  LNestedObj: TObject;
  LNestedType: TRttiType;
  LMethod: TRttiMethod;
  LNestedJSON: TJSONObject;
begin
  case AProp.PropertyType.TypeKind of
    tkUString, tkString, tkWString, tkLString, tkChar, tkWChar:
      AProp.SetValue(AInstance, AValue);
      
    tkInteger:
      AProp.SetValue(AInstance, StrToIntDef(AValue, 0));
      
    tkInt64:
      AProp.SetValue(AInstance, StrToInt64Def(AValue, 0));
      
    tkFloat:
      begin
        if SameText(AProp.PropertyType.Name, 'TDateTime') or
           SameText(AProp.PropertyType.Name, 'TDate') or
           SameText(AProp.PropertyType.Name, 'TTime') then
        begin
          AProp.SetValue(AInstance, TryISO8601ToDateTime(AValue));
        end
        else
        begin
          AProp.SetValue(AInstance, StrToFloatDef(AValue, 0.0));
        end;
      end;
      
    tkClass:
      begin
        if Assigned(AJSONValue) and (AJSONValue is TJSONObject) then
        begin
          LNestedJSON := TJSONObject(AJSONValue);
          LNestedType := AProp.PropertyType;
          LMethod := LNestedType.GetMethod('Create');
          if Assigned(LMethod) then
          begin
            LNestedObj := LMethod.Invoke(LNestedType.AsInstance.MetaclassType, []).AsObject;
            AProp.SetValue(AInstance, LNestedObj);
            BindNested(LNestedJSON, LNestedObj);
          end;
        end;
      end;
      
    tkEnumeration:
      begin
        if SameText(AProp.PropertyType.Name, 'Boolean') then
        begin
          AProp.SetValue(AInstance, SameText(AValue, 'true') or (AValue = '1') or SameText(AValue, 'yes'));
        end
        else
        begin
          AProp.SetValue(AInstance, TValue.FromOrdinal(AProp.PropertyType.Handle, GetEnumValue(AProp.PropertyType.Handle, AValue)));
        end;
      end;
  end;
end;

class procedure THorseDTO.BindNested(const AJSONObj: TJSONObject; const AInstance: TObject);
var
  LContext: TRttiContext;
  LType: TRttiType;
  LProp: TRttiProperty;
  LStrValue: string;
  LJSONItem: TJSONValue;
begin
  LContext := TRttiContext.Create;
  try
    LType := LContext.GetType(AInstance.ClassType);
    if not Assigned(LType) then
      Exit;

    for LProp in LType.GetProperties do
    begin
      if not LProp.IsWritable then
        Continue;

      LStrValue := '';
      LJSONItem := nil;

      {$IF DEFINED(FPC)}
      LJSONItem := AJSONObj.Find(LProp.Name);
      if not Assigned(LJSONItem) then
        LJSONItem := AJSONObj.Find(LowerCase(LProp.Name));
      if Assigned(LJSONItem) then
        LStrValue := LJSONItem.AsString;
      {$ELSE}
      LJSONItem := AJSONObj.GetValue(LProp.Name);
      if not Assigned(LJSONItem) then
        LJSONItem := AJSONObj.GetValue(LowerCase(LProp.Name));
      if Assigned(LJSONItem) then
        LStrValue := LJSONItem.Value;
      {$ENDIF}

      if (Assigned(LJSONItem)) or (LStrValue <> '') then
      begin
        SetPropertyValue(LProp, AInstance, LStrValue, LJSONItem);
      end;
    end;
  finally
    LContext.Free;
  end;
end;

class procedure THorseDTO.Bind(const AReq: THorseRequest; const AInstance: TObject);
var
  LContext: TRttiContext;
  LType: TRttiType;
  LProp: TRttiProperty;
  LStrValue: string;
  LJSONValue: TJSONValue;
  LJSONObj: TJSONObject;
  LJSONItem: TJSONValue;
  LHasBodyJSON: Boolean;
begin
  LContext := TRttiContext.Create;
  try
    LType := LContext.GetType(AInstance.ClassType);
    if not Assigned(LType) then
      Exit;

    LHasBodyJSON := False;
    LJSONObj := nil;
    
    if (AReq.Body<TObject> <> nil) and AReq.Body<TObject>.InheritsFrom({$IF DEFINED(FPC)}TJSONData{$ELSE}TJSONValue{$ENDIF}) then
    begin
      LJSONValue := {$IF DEFINED(FPC)}TJSONData{$ELSE}TJSONValue{$ENDIF}(AReq.Body<TObject>);
      if LJSONValue is TJSONObject then
      begin
        LJSONObj := TJSONObject(LJSONValue);
        LHasBodyJSON := True;
      end;
    end
    else
    begin
      LStrValue := AReq.Body;
      if not LStrValue.Trim.IsEmpty and LStrValue.StartsWith('{') then
      begin
        try
          {$IF DEFINED(FPC)}
          LJSONObj := GetJSON(LStrValue) as TJSONObject;
          {$ELSE}
          LJSONObj := TJSONObject.ParseJSONValue(LStrValue) as TJSONObject;
          {$ENDIF}
          LHasBodyJSON := Assigned(LJSONObj);
        except
          // ignora
        end;
      end;
    end;

    try
      for LProp in LType.GetProperties do
      begin
        if not LProp.IsWritable then
          Continue;

        LStrValue := '';
        LJSONItem := nil;

        if LHasBodyJSON and Assigned(LJSONObj) then
        begin
          {$IF DEFINED(FPC)}
          LJSONItem := LJSONObj.Find(LProp.Name);
          if not Assigned(LJSONItem) then
            LJSONItem := LJSONObj.Find(LowerCase(LProp.Name));
          if Assigned(LJSONItem) then
            LStrValue := LJSONItem.AsString;
          {$ELSE}
          LJSONItem := LJSONObj.GetValue(LProp.Name);
          if not Assigned(LJSONItem) then
            LJSONItem := LJSONObj.GetValue(LowerCase(LProp.Name));
          if Assigned(LJSONItem) then
            LStrValue := LJSONItem.Value;
          {$ENDIF}
        end;

        if not Assigned(LJSONItem) and not LHasBodyJSON then
        begin
          if AReq.Params.TryGetValue(LProp.Name, LStrValue) or
             AReq.Params.TryGetValue(LowerCase(LProp.Name), LStrValue) or
             AReq.Query.TryGetValue(LProp.Name, LStrValue) or
             AReq.Query.TryGetValue(LowerCase(LProp.Name), LStrValue) or
             AReq.ContentFields.TryGetValue(LProp.Name, LStrValue) or
             AReq.ContentFields.TryGetValue(LowerCase(LProp.Name), LStrValue) then
          begin
            // populado
          end;
        end;

        if (Assigned(LJSONItem)) or (LStrValue <> '') then
        begin
          SetPropertyValue(LProp, AInstance, LStrValue, LJSONItem);
        end;
      end;
    finally
      if LHasBodyJSON and (AReq.Body<TObject> = nil) and Assigned(LJSONObj) then
        LJSONObj.Free;
    end;
  finally
    LContext.Free;
  end;
end;

class procedure THorseDTO.Validate(const AInstance: TObject);
var
  LContext: TRttiContext;
  LType: TRttiType;
  LProp: TRttiProperty;
  LAttr: TCustomAttribute;
  LValidationAttr: THorseDTOValidationAttribute;
  LPropValue: TValue;
  LErrMsg: string;
  LErrors: TList<THorseDTOValidationErrorDetail>;
  LDetail: THorseDTOValidationErrorDetail;
  LNewDetail: THorseDTOValidationErrorDetail;
  LNestedObj: TObject;
begin
  LErrors := TList<THorseDTOValidationErrorDetail>.Create;
  try
    LContext := TRttiContext.Create;
    try
      LType := LContext.GetType(AInstance.ClassType);
      if not Assigned(LType) then
        Exit;

      for LProp in LType.GetProperties do
      begin
        LPropValue := LProp.GetValue(AInstance);

        for LAttr in LProp.GetAttributes do
        begin
          if LAttr.InheritsFrom(THorseDTOValidationAttribute) then
          begin
            LValidationAttr := THorseDTOValidationAttribute(LAttr);
            if not LValidationAttr.IsValid(LPropValue, LErrMsg) then
            begin
              LDetail.Field := LProp.Name;
              LDetail.Message := LErrMsg;
              LErrors.Add(LDetail);
            end;
          end;
        end;

        if LProp.PropertyType.TypeKind = tkClass then
        begin
          LNestedObj := LPropValue.AsObject;
          if Assigned(LNestedObj) then
          begin
            try
              Validate(LNestedObj);
            except
              on E: EHorseDTOValidationError do
              begin
                for LDetail in E.Errors do
                begin
                  LNewDetail := LDetail;
                  LNewDetail.Field := LProp.Name + '.' + LNewDetail.Field;
                  LErrors.Add(LNewDetail);
                end;
              end;
            end;
          end;
        end;
      end;
    finally
      LContext.Free;
    end;

    if LErrors.Count > 0 then
    begin
      raise EHorseDTOValidationError.Create(LErrors.ToArray);
    end;
  finally
    LErrors.Free;
  end;
end;

{ THorseDTO<T> }

class function THorseDTO<T>.BindAndValidate(const AReq: THorseRequest): T;
begin
  Result := T.Create;
  try
    THorseDTO.Bind(AReq, Result);
    THorseDTO.Validate(Result);
  except
    Result.Free;
    raise;
  end;
end;

class function THorseDTO<T>.AsMiddleware: THorseCallback;
begin
  Result :=
    procedure(Req: THorseRequest; Res: THorseResponse; Next: TNextProc)
    var
      LInstance: T;
      LJSONObj: TJSONObject;
    begin
      LInstance := T.Create;
      try
        THorseDTO.Bind(Req, LInstance);
        THorseDTO.Validate(LInstance);
        Req.Body(LInstance);
      except
        on E: EHorseDTOValidationError do
        begin
          LInstance.Free;
          LJSONObj := E.ToJSONObject;
          try
            {$IF DEFINED(FPC)}
            Res.Send(LJSONObj.AsJSON).Status(THTTPStatus.BadRequest);
            {$ELSE}
            Res.Send(LJSONObj.ToJSON).Status(THTTPStatus.BadRequest);
            {$ENDIF}
          finally
            LJSONObj.Free;
          end;
          raise EHorseCallbackInterrupted.Create;
        end;
        on E: Exception do
        begin
          LInstance.Free;
          Res.Send(E.Message).Status(THTTPStatus.BadRequest);
          raise EHorseCallbackInterrupted.Create;
        end;
      end;
      Next;
    end;
end;

end.
