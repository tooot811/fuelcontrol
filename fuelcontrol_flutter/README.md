# FuelControl ⛽

Aplicativo Flutter para registrar abastecimentos, acompanhar despesas e estimar o consumo do veículo.

## Funcionalidades
- Resumo de gastos e litros abastecidos.
- Cadastro de abastecimentos (data, litros, preço por litro e hodômetro).
- Histórico com opção de excluir registros.
- Cálculo de consumo médio entre abastecimentos com hodômetro informado.
- Cadastro simples do veículo.
- Persistência local usando `shared_preferences`.

## Como executar
1. Instale o Flutter e configure o Android Studio ou VS Code.
2. Extraia este projeto.
3. No terminal, dentro da pasta `fuelcontrol_flutter`, execute:
   ```bash
   flutter pub get
   flutter run
   ```

## Publicar no GitHub
Crie um repositório vazio no GitHub com o nome `fuelcontrol`. Depois, dentro desta pasta:
```bash
git init
git add .
git commit -m "Primeira versão do FuelControl"
git branch -M main
git remote add origin https://github.com/SEU-USUARIO/fuelcontrol.git
git push -u origin main
```
Substitua `SEU-USUARIO` pelo seu nome de usuário do GitHub.

> Os dados ficam salvos localmente no aparelho. Esta versão não utiliza conta ou servidor.
