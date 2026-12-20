# RattleGraph · Local LLM agent

The scripts assume the local toolchain layout described below. Compile `crm_demo.rt` using the rebuild command before the first run. Double-click **Run RattleGraph.cmd**. All inference runs locally on the CPU. There is no API key, cloud service or message delivery.

| Option | Action |
| --- | --- |
| 1 | Run Qwen on a demo request and generate a suggested question. |
| 2 | See a high-scoring billing dispute routed to a person. |
| 3 | Answer six yes/no questions and enter a short English note (1–500 characters). |
| 4–5 | Try the original rules without loading Qwen. |
| 6 | Exit. |

## How a decision works

Rattle scores the flags, identifies the permitted next step and asks whether the note needs human review. The PowerShell adapter runs the local Qwen model through llama.cpp, constraining that answer to yes or no. An explicit opt-out pattern skips inference and selects review. Only a valid no allows Rattle to continue to its recommended action. Invalid responses or process failures stop the run or select review.

For a demo or follow-up, a second model call completes a short question. A format check falls back to a fixed template when necessary. Missing contact, interest or budget questions use Rattle templates. The launcher displays suggestions only. No CRM connection is required. Treat the output as a draft and review it yourself. A small model can misclassify notes, and the English opt-out patterns cannot cover every refusal. Use synthetic notes without private details. Prompts use a temporary file removed after each inference.

- `crm_demo.rt` runs the agent in Rattle's Rust dialect, with the standard library.
- `LocalAgent.ps1` handles the Windows model process, prompts, output checks and WSL communication. It uses the local `check.gbnf` grammar for routing.
- `--llm` scores automatically, prints a MODEL question, and reads one line. `--stdio` retains the original external tool protocol. These modes are mutually exclusive.
- `local-llm/` contains the CPU runtime and the model. Keep this folder out of source control.

## Scoring and routing

1. The local planner selects `score`. The agent records the result in its state.
2. Missing contact details take priority, then missing interest. At 70 points or more the agent drafts a demo invitation. Below 70 it asks for a missing budget or drafts a general follow-up.
3. The turn ends with one recommendation. A controller can choose human review after scoring. Unknown, repeated and out-of-order tools consume a turn and cannot execute. The limit is four turns.

The six flags represent facts already extracted from a lead. They carry the example CRM weights for email (10), phone (15), company (10), interest (25), budget (20) and a keyword in notes or interest (20). Set `hot` once if any of urgent, demo, meeting, buy, automation, ai, crm or enterprise matched. Text extraction is outside this prototype. The threshold and routing are demo choices.

## Run the tests or rebuild

From PowerShell in this folder run the first two lines to test the existing binary, then the third to test real inference. The final command rebuilds the agent after editing the Rattle source. It replaces only the LLM-enabled binary in WSL.

```powershell
$kit = '/opt/rattlegrapg-3237c1496'
wsl.exe -d Ubuntu -u nobody --exec bash test.sh
.\Test-LocalAgent.ps1
wsl.exe -d Ubuntu -u nobody --exec env HOME=$kit "$kit/bin/rattle-run" --proved --threads 3 -o "$kit/rattlegrapg-llm" crm_demo.rt -- email interest
```

Rattle's proved mode covers its own proof obligations. It does not prove the business rules, model decisions or Windows host.

## Components

- [Qwen2.5 0.5B Instruct Q4_K_M](https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/blob/main/qwen2.5-0.5b-instruct-q4_k_m.gguf) saved as `local-llm/qwen.gguf`. SHA-256 `74a4da8c9fdbcd15bd1f6d01d621410d31c6fc00986f5eb687824e7b93d7a9db`.
- [llama.cpp b13526 for Windows CPU](https://github.com/ggml-org/llama.cpp/releases/download/b13526/llama-b13526-bin-win-cpu-x64.zip) extracted to `local-llm/runtime`. Archive SHA-256 `143ba3c139075cff930f65b2a8a042e4fdfbb1494df7d594e785d2d8a5477be2`.
- Tool loop inspired by [Rig](https://rig.rs/docs/concepts/tools/).
- [Anthropic Rattle](https://github.com/anthropics/rattle) is an experimental research preview.
- The example uses the [unofficial Linux x86-64 rattleup release](https://github.com/mikamika06/rattleup/releases/tag/rattle-3237c1496) including its prebuilt proof cache. The archive and compiler checksums were checked against the published digests. This does not establish independent trust in the build.
