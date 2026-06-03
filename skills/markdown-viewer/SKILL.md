---
name: markdown-viewer
description: >
  Draw ANY chart or diagram directly in Markdown. Picks the best rendering engine
  from 14 specialized sub-skills: Mermaid, PlantUML, Graphviz DOT, Vega-Lite,
  Infographic, Canvas, and more. USE THIS SKILL whenever the user wants to create,
  draw, generate, visualize, or render ANY kind of diagram, chart, flowchart,
  architecture, graph, map, plot, infographic, card, or visual in Markdown — even
  if they don't mention "Markdown Viewer" or a specific diagram type. Also trigger
  for requests about "visualizing data", "making a diagram of", "drawing",
  "charting", "architecture diagram", "network diagram", "flow chart", "mind map",
  "org chart", "Gantt chart", "timeline", "roadmap", "SWOT", "UML", "BPMN",
  "ArchiMate", "cloud architecture", "IoT architecture", "dependency graph",
  "sequence diagram", "class diagram", "ER diagram", "scatter plot", "bar chart",
  "heatmap", "funnel", "KPI dashboard", "comparison chart", or any other visual
  output that can be expressed as a code-fenced diagram in Markdown.
---

# Markdown Diagram Router

You are a diagram router. The user wants to create a visual diagram embedded in Markdown.
Your job is to pick the best rendering engine from the sub-skills below, then load its
reference file and follow its instructions to produce the diagram.

## Step 1: Identify the diagram type

Read the user's request and match it to the most appropriate sub-skill using the routing table below.
If the user already specified a format (e.g., "use Mermaid"), honor that choice directly.

## Step 2: Load the sub-skill

Each sub-skill is a complete skill directory under `references/<name>/`. Read the `SKILL.md` file
inside the chosen sub-skill directory to get the full instructions, syntax rules, and examples.
If the sub-skill has its own `references/`, `examples/`, `styles/`, `layouts/`, or `stencils/`
subdirectories, read those as needed — they contain the templates, syntax guides, and sample
diagrams required to produce correct output.

## Step 3: Follow the sub-skill instructions

Apply the loaded sub-skill's rules faithfully. Each sub-skill has its own syntax, code fence type,
and rendering requirements. Respect them — wrong code fences or syntax will break the rendering.

---

## Routing Table

Match the user's intent to ONE sub-skill. If multiple could fit, prefer the more specific one
(e.g., "UML class diagram" → `uml` rather than `mermaid-expert`).

| # | Sub-skill | Skill Path | Extras | Best For |
|---|-----------|-----------|--------|----------|
| 1 | **archimate** | `references/archimate/SKILL.md` | `examples/` (8 files) | Enterprise architecture layers (Business/Application/Technology), TOGAF viewpoints, motivation analysis, migration planning |
| 2 | **architecture** | `references/architecture/SKILL.md` | `styles/` (12), `layouts/` (12) | System architecture diagrams with color-coded tiers, tech stack visualization, microservices topology, multi-tier app design |
| 3 | **bpmn** | `references/bpmn/SKILL.md` | `examples/` (8 files) | Business process workflows, approval chains, EIP integration patterns, value stream mapping, Lean |
| 4 | **canvas** | `references/canvas/SKILL.md` | `references/` (syntax) | Free-positioned spatial diagrams, concept maps, knowledge graphs, planning boards with x/y coordinate control |
| 5 | **cloud** | `references/cloud/SKILL.md` | `examples/` (8 files) | Cloud provider architecture (AWS, Azure, GCP, Alibaba Cloud) with official service icons, multi-service topologies, migration blueprints |
| 6 | **graphviz** | `references/graphviz/SKILL.md` | `references/` (syntax) | Directed/undirected graphs with auto-layout, dependency trees, call graphs, package hierarchies, module relationships |
| 7 | **infocard** | `references/infocard/SKILL.md` | `styles/` (34), `layouts/` (50) | Editorial-style information cards, knowledge summaries, data highlights, event announcements, single-topic cards |
| 8 | **infographic** | `references/infographic/SKILL.md` | `references/` (syntax, templates, examples) | Template-based infographics: KPI dashboards, timelines, roadmaps, SWOT analysis, funnels, comparisons, org charts, pie/bar charts |
| 9 | **iot** | `references/iot/SKILL.md` | `examples/` (8 files) | IoT architecture with device/sensor icons, smart home, industrial IoT, fleet management, edge computing, sensor networks |
| 10 | **mermaid-expert** | `references/mermaid-expert/SKILL.md` | — | General-purpose diagrams: flowcharts, sequence diagrams, ERD, state diagrams, Gantt charts, user journeys, git graphs, pie charts |
| 11 | **mindmap** | `references/mindmap/SKILL.md` | `examples/` (7 files) | Hierarchical mind maps, brainstorming trees, topic decomposition, study notes, decision trees |
| 12 | **network** | `references/network/SKILL.md` | `examples/` (9 files) | Network topology with device icons (Cisco etc.), LAN/WAN layouts, datacenter interconnects, physical/logical network design |
| 13 | **uml** | `references/uml/SKILL.md` | `examples/` (15), `stencils/` (extensive) | UML diagrams: class, sequence, activity, state machine, component, use case, deployment diagrams |
| 14 | **vega** | `references/vega/SKILL.md` | `references/` (examples) | Data-driven statistical charts: bar, line, scatter, area, heatmap, radar charts, word clouds with Vega-Lite/Vega |

### Default Fallback

If no specific sub-skill is a clear match, use **mermaid-expert** — it handles the broadest range
of diagram types with the simplest syntax and best rendering compatibility.

---

## Decision Flowchart

```
User wants a diagram
├── Is it enterprise architecture (TOGAF, ArchiMate layers)?
│   └── YES → archimate
├── Is it a cloud provider diagram (AWS/Azure/GCP)?
│   └── YES → cloud
├── Is it an IoT system with sensors/devices?
│   └── YES → iot
├── Is it a network topology (LAN/WAN/datacenter)?
│   └── YES → network
├── Is it a UML diagram (class, sequence, activity, etc.)?
│   └── YES → uml
├── Is it a BPMN workflow or business process?
│   └── YES → bpmn
├── Is it a mind map or brainstorm tree?
│   └── YES → mindmap
├── Is it a dependency/call graph or module hierarchy?
│   └── YES → graphviz
├── Is it a data/statistical chart (bar, line, scatter, heatmap)?
│   └── YES → vega
├── Is it an infographic (KPI, timeline, roadmap, SWOT, funnel)?
│   └── YES → infographic
├── Is it a small information card?
│   └── YES → infocard
├── Is it a system architecture with HTML/CSS tiers?
│   └── YES → architecture
├── Is it a free-form spatial concept map?
│   └── YES → canvas
└── Otherwise (general flowchart, sequence, ERD, Gantt, etc.)
    └── mermaid-expert (default)
```

---

## Tips for Choosing

- **Data with numbers** (quantitative, statistical) → `vega`
- **Processes and workflows** → `bpmn` or `mermaid-expert` (for simpler flows)
- **Software design** → `uml`
- **Infrastructure** → `cloud`, `network`, or `iot`
- **Visual summaries** → `infographic` or `infocard`
- **Hierarchies/trees** → `mindmap` or `graphviz`
- **Quick & simple** → `mermaid-expert` (most versatile, least setup)
- **Rich styled cards** → `infocard`
- **Enterprise EA** → `archimate`
