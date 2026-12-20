# RattleGraph

RattleGraph is a small Rattle library for connecting multiple agents. Each agent is a function that updates shared state and returns an output label. The graph maps that label to the next agent. A run stops on completion, an error, or a caller-defined step limit.

## Use in a Rattle program

Copy [rattlegrapg.rt](rattlegrapg.rt) next to your program's entry file. Use this exact filename for the module import. The graph uses Rattle's standard library and Rust dialect. It works without a model, network access or a Windows host.

```rust
#![dialect(Rust)]
mod rattlegrapg;
use rattlegrapg::{Graph, Step};

fn writer(text: &mut String) -> Step {
    text.push_str("Hello");
    Step::Next("ready")
}

fn editor(text: &mut String) -> Step {
    text.push_str(" from RattleGraph");
    Step::Done
}

fn main() {
    let mut graph = Graph::<String>::new();
    graph.add_agent("writer", writer).unwrap();
    graph.add_agent("editor", editor).unwrap();
    graph.connect("writer", "ready", "editor").unwrap();

    let mut text = String::new();
    let trace = graph.run("writer", &mut text, 2).unwrap();
    println!("{} agents ran", trace.len());
    println!("{}", text);
}
```

See [usage.rt](usage.rt) for a workflow that branches depending on the input. With a compatible [rattle-run](https://github.com/mikamika06/rattleup) on Linux x86-64, run these commands from the repository root.

```sh
rattle-run --proved usage.rt
rattle-run --proved graph_tests.rt
```

## API

| Operation | Behavior |
| --- | --- |
| `Graph::<S>::new()` | Create a reusable graph over your state type. |
| `add_agent(name, handler)` | Register a function of type `fn(&mut S) -> Step`. Names must be unique and nonempty. |
| `connect(from, label, to)` | Register a single destination for an output. Add both agents first. |
| `run(start, &mut state, max_steps)` | Execute the handlers and return the ordered list of visited names or an error. |
| `Step::Next(label)` | Follow the edge associated with the handler's output. |
| `Step::Done` | Complete the run successfully. |
| `Step::Fail(reason)` | Stop with the supplied error. |

Execution is sequential. Cycles are allowed. Every call counts toward the step limit. Errors leave prior state changes in place. The limit cannot interrupt a single blocked handler. Agent names, output labels and error reasons are static strings. Put dynamic messages and data in your state.

## Optional local model

[rattlellm.rt](rattlellm.rt) provides `complete(prompt)` over standard input and output. The [model integration test](model_test.rt) uses two separate model calls. The first agent writes text and the second produces a title from that text.

A host reads each line starting with `MODEL `, sends the remaining text to its provider, then writes one nonempty response line and flushes. Prompts are limited to 1,500 bytes with no ASCII control characters. Reserve the prefix for model requests. Treat model output as untrusted data.

The example Windows host uses Ubuntu WSL with the community compiler at `/opt/rattlegrapg-3237c1496/bin/rattle-run`. Adjust the path and WSL account in [Run-WithQwen.ps1](Run-WithQwen.ps1) to match your setup. The compiler needs a writable cache directory. See [local setup](CRM_EXAMPLE.md#components) for the model and runtime links. The downloaded binaries and model weights are excluded from Git.

```powershell
.\Run-WithQwen.ps1 -Program model_test.rt -Verbose
```

## Project status

The core library and [graph tests](graph_tests.rt) are independent of the [CRM example](CRM_EXAMPLE.md). The Windows example requires additional local setup. No CRM account or real lead data is included. This is an experimental project built with [Anthropic Rattle](https://github.com/anthropics/rattle). Compiler proof checks do not establish application correctness or model accuracy.
