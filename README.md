# Horse DTO & Validation Middleware

Middleware de auto-binding e validação declarativa de dados para o framework **Horse**. 

Projetado para eliminar código repetitivo (*boilerplate*) em seus controllers, realizando a desserialização automática do payload da requisição (JSON, Query params, Route params e Form fields) e executando validações declarativas baseadas em atributos customizados antes que a requisição chegue ao seu controller.

---

## ⚙️ Instalação

A instalação é feita de forma simples através do gerenciador de pacotes [`boss`](https://github.com/HashLoad/boss):

```sh
boss install horse-dto
```

---

## ⚡️ Como usar

### 1. Declare seu DTO e as Regras de Validação

Defina uma classe contendo propriedades públicas marcadas com os atributos de validação:

```delphi
unit DTO.Usuario;

interface

uses
  Horse.DTO;

type
  TUsuarioCadastroDTO = class
  private
    FNome: string;
    FEmail: string;
    FIdade: Integer;
  public
    [Required('O nome é obrigatório')]
    [MinLength(3, 'O nome deve ter no mínimo 3 caracteres')]
    property Nome: string read FNome write FNome;

    [Required('O e-mail é obrigatório')]
    [Email('E-mail em formato inválido')]
    property Email: string read FEmail write FEmail;

    [Range(18, 120, 'O usuário deve ter entre 18 e 120 anos')]
    property Idade: Integer read FIdade write FIdade;
  end;

implementation

end.
```

### 2. Registre o Middleware na Rota

Basta adicionar o middleware genérico `THorseDTO<T>.AsMiddleware()` ao registrar a rota no Horse. Os dados já virão validados e injetados de forma automática no corpo da requisição:

```delphi
uses
  Horse,
  Horse.DTO,
  DTO.Usuario;

procedure CadastrarUsuario(Req: THorseRequest; Res: THorseResponse);
var
  LInput: TUsuarioCadastroDTO;
begin
  // 1. Obtenha o DTO validado a partir do Req.Body
  LInput := Req.Body<TUsuarioCadastroDTO>;
  
  // 2. Processe seus dados com total segurança!
  // O ciclo de vida da memória do objeto é controlado automaticamente pelo middleware.
  Res.Send('Usuário ' + LInput.Nome + ' cadastrado com sucesso!');
end;

begin
  // Registra o middleware THorseDTO<TUsuarioCadastroDTO>.AsMiddleware() na rota correspondente
  THorse.Post('/usuarios', [THorseDTO<TUsuarioCadastroDTO>.AsMiddleware()], CadastrarUsuario);

  THorse.Listen(9000);
end.
```

Se a requisição contiver dados inválidos, o middleware responde automaticamente com o código HTTP **`400 Bad Request`** contendo a lista estruturada de falhas e encerra o pipeline da requisição:

```json
{
  "error": "Erro de validação de DTO",
  "errors": [
    {
      "field": "Email",
      "message": "E-mail em formato inválido"
    },
    {
      "field": "Idade",
      "message": "O usuário deve ter entre 18 e 120 anos"
    }
  ]
}
```

---

## 🛠️ Atributos de Validação Disponíveis

O middleware disponibiliza diversos validadores nativos de prateleira:

| Atributo | Parâmetros | Descrição |
|---|---|---|
| `[Required]` | Mensagem | Valida se a propriedade foi preenchida. (Evita strings vazias ou nulas). |
| `[MinLength]` | Tamanho mínimo, Mensagem | Valida o comprimento mínimo de caracteres de uma string. |
| `[MaxLength]` | Tamanho máximo, Mensagem | Valida o comprimento máximo de caracteres de uma string. |
| `[Range]` | Mínimo, Máximo, Mensagem | Valida se um número (Integer/Float) está dentro de uma faixa especificada. |
| `[Email]` | Mensagem | Valida se o formato do e-mail é compatível utilizando expressões regulares. |
| `[Pattern]` | Regex, Mensagem | Valida o valor da propriedade contra uma Expressão Regular customizada. |
| `[CustomValidator]` | ClasseValidador, Mensagem | Executa lógica de validação complexa personalizada. |

---

## 🔌 Validação Personalizada (*Custom Validator*)

Para implementar uma validação complexa (ex: checar duplicidade no banco de dados ou verificar CPF/CNPJ), crie uma classe que implemente a interface `IHorseDTOValidator`:

```delphi
type
  TValidadorCPF = class(TInterfacedObject, IHorseDTOValidator)
  public
    function Validate(const AValue: TValue; out AErrorMessage: string): Boolean;
  end;

function TValidadorCPF.Validate(const AValue: TValue; out AErrorMessage: string): Boolean;
begin
  Result := ValidarCPF(AValue.AsString); // Sua função de validação de CPF
  if not Result then
    AErrorMessage := 'CPF informado é inválido';
end;
```

Em seguida, marque a propriedade do seu DTO:

```delphi
[CustomValidator(TValidadorCPF)]
property CPF: string read FCPF write FCPF;
```

---

## ⚙️ Compatibilidade

* **Compiladores:** Delphi XE7+ e Lazarus/FPC.
* **Sistemas Operacionais:** Windows e Linux.
* **Tipos de Origem:** Mapeia propriedades vindas de JSON (Body), Query string, Route Params (`:id`) e Form Fields (application/x-www-form-urlencoded).
* **DTOs Aninhados:** Suporta validação e mapeamento recursivo de classes internas.

---

## 📄 Licença

Este projeto está licenciado sob a [Apache License 2.0](LICENSE).
