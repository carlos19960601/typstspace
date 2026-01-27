// ===== 文档样式定义 =====

// 原文样式
#let orig(content) = text(
  font: "Georgia",
  size: 1.2em,
  content
)

// 译文样式
#let trans(content) = text(
  font: "Maple Mono NF",
  size: 1em,
  style: "italic",
  fill: gray,
  weight: 500,
  content
)

// 段落对照
#let para(original, translation) = {
  block(
    width: 100%,
    breakable: true,
    [
      #orig[#original]
      #v(-6pt)
      #trans[#translation]
    ]
  )
}

// 标题对照
#let bilingualTitle(original, translation) = {
  block(
    width: 100%,
    breakable: true,
    [
      #orig[#original]
      #h(-6pt)
      #trans[#translation]
    ]
  )
}




// ===== 文档内容 =====

#set page(paper: "a4")
#set heading(numbering: "1.i")
#set par( leading: 0.65em)

#show link: set text(fill: blue, weight: 700)
#show link: underline



= Introduction 简介

#para[
What does it actually take to train a high-performance LLM today?
][
如今要训练出一个高性能的大语言模型，实际需要具备哪些条件？
]

#para[
Published research makes it look #highlight()[straightforward]: strategic architecture choices, carefully curated datasets, and sufficient compute. The results are polished, the ablations are structured and clean. Every decision seems obvious in hindsight. But those reports only show what worked and apply a bit of rosy retrospection – they don’t capture the 2am dataloader debugging sessions, the loss spikes, or the subtle tensor parallelism bug (see later!) that quietly sabotages your training. The reality is messier, more iterative, and full of decisions that don’t make it into the final paper.
][
已发表的研究成果让这一切看起来#highlight()[轻而易举]：精妙的架构选择、精心筛选的数据集，以及充足的计算资源。实验结果打磨得无可挑剔，消融实验设计规整、逻辑清晰。事后看来，每一个决策似乎都显而易见。但这些报告只展示了最终有效的方案，还带了些 “事后诸葛亮” 的美化滤镜 —— 它们没有记录那些凌晨 2 点调试数据加载器的深夜、训练损失突然飙升的崩溃时刻，也没有提及那个隐秘的张量并行 bug（后文详述！）如何悄无声息地破坏你的训练过程。现实远比这混乱，充满了反复迭代，那些没被写进最终论文的决策，才是训练过程的常态。
]


#para[
Join us as we look behind the scenes of training SmolLM3, a 3B multilingual reasoning model trained on 11T tokens. This is not an ordinary blog post, but rather the untangling of a spiderweb of decisions, discoveries, and dead ends that led to deep insights into what it takes to build world-class language models.
][
欢迎与我们一同探秘 SmolLM3 的训练幕后 —— 这是一款基于 11 万亿 tokens 训练而成的 30 亿参数多语言推理模型。本文绝非一篇普通的博客文章，而是对一张由决策、发现与死胡同交织而成的 “蛛网” 的拆解：正是这些曲折探索，让我们深刻洞悉了打造世界级语言模型的核心要义。
]



#para[
It is also the final opus in our model-training long-form series: we’ve worked through building datasets at scale (FineWeb), orchestrating thousands of GPUs to sing in unison (Ultra Scale Playbook), and selecting the best evaluations at each step of the process (Evaluation Guidebook). Now we shape it all together to build a strong AI model. We’ll walk you through the complete journey – not just the final recipe that worked, but the failures, infrastructure breakdowns, and debugging processes that shaped every decision.
][
本文亦是我们模型训练长篇系列的收官之作：此前，我们已深入探讨了大规模数据集的构建（FineWeb 项目）、如何协调数千块 GPU 实现高效协同（超大规模训练实操手册），以及在训练各阶段筛选最优评估方案（评估指南）。如今，我们将这些经验融会贯通，只为打造一款高性能 AI 模型。我们将带您完整复盘这段训练之旅 —— 不仅分享最终行之有效的技术方案，更会坦诚剖析那些影响每一个决策的失败尝试、基础设施故障与调试过程。
]



#para[
The story reads like a drama: you’ll see how promising small-scale ablations sometimes don’t translate at scale, why we restarted a training after 1T tokens, how we balanced the competing objectives of multilinguality, math, and code while maintaining strong English performance, and finally how we post-trained a hybrid reasoning model.
][
这段历程堪称一部跌宕起伏的 “研发 drama”：你将看到，那些在小规模消融实验中前景可期的方案，为何有时无法迁移到大规模训练场景；我们为何在完成 1 万亿 tokens 训练后，毅然重启整个训练流程；如何在兼顾多语言、数学与代码能力这些相互制衡的目标时，仍能维持出色的英文性能；以及最终，我们是如何通过后续训练打造出一款混合推理模型的。
]


#para[
We also tried to avoid a cold list of all we did in favour of an organized story through our adventure. Think of this as a guide for anyone trying to go from “we have a great dataset and GPUs” to “we built a really strong model”. We hope being this open will help close the gap between research and production, and make your next training run a little less chaotic.
][
我们刻意避免罗列枯燥的操作清单，转而以有条理的叙事形式，完整呈现这段研发探索之旅。不妨将本文视为一份实操指南 —— 专为那些希望从 “拥有优质数据集与算力资源” 迈向 “成功打造高性能模型” 的开发者量身打造。我们期望这份毫无保留的经验分享，能够拉近科研与生产落地之间的距离，让你下一次的模型训练少一些混乱，多一份从容。
]

== How to read this blog post 如何阅读本文

#para[
You don’t need to read this blog post from top to bottom, and at this point it’s too long to realistically read end-to-end in one sitting anyway. The blog post is structured in several distinct pieces that can be skipped or read individually:
][
您无需按从头到尾的顺序阅读本文 —— 况且就目前篇幅而言，想要一次完整读完也并不现实。本文被拆分为多个相对独立的章节，您可选择性跳过或单独阅读：
]



#para[
- *Training compass*: A high-level discussion about whether or not you should pretrain your own model. We walk you through fundamental questions to ask yourself before burning through all your VC money, and how to think systematically through the decision process. This is a high-level section, if you want to skip straight to the technical content, scroll quickly past this part.
][
- *训练方向罗盘*：本节将宏观探讨 “是否有必要自研预训练模型” 这一核心问题。我们会带您梳理在耗尽风投资金前必须深思的核心问题，以及如何通过系统化思维拆解决策过程。本节为宏观综述内容，若您希望直接切入技术细节，可快速跳过此部分。
]

#para[
- *Pretraining*: The sections following the training compass cover everything you need to know to build a solid recipe for your own pretraining run: how to run ablations, select evaluations, mix data sources, make architecture choices, tune hyperparameters, and finally endure the training marathon. This section also applies if you’re not planning to pretrain from scratch but are interested in continued pretraining (aka mid-training).
][
- *预训练阶段*：紧跟 “训练方向罗盘” 后的本节内容，将全面覆盖搭建高效预训练方案所需的核心知识：如何开展消融实验、筛选评估方法、混合数据源、进行架构选型、调优超参数，以及最终坚持完成这场 “训练马拉松”。即便你不打算从零开始预训练，而是关注续训（又称中途训练），本节内容同样适用。
]

#para[
- *Post-training*: In this part of the blog you’ll learn all the tricks needed to get most out of your pretrained models. Learn the whole post-training alphabet starting with SFT, DPO and GRPO as well as the dark arts and alchemy of model merging. Most of the knowledge about making these algorithms work well is learned through painful lessons, and we’ll share our experience here to hopefully spare you some of them.
][
- *后训练阶段*：本节将为你揭秘充分挖掘预训练模型潜力的各类实用技巧。你将系统掌握后训练领域的核心技术体系，涵盖监督微调（SFT）、直接偏好优化（DPO）、群组相对策略优化（GRPO）等关键方法，同时还会深入了解模型融合这门如同 “黑魔法” 般精妙的优化技艺。这些算法的高效应用方案，大多源于无数次惨痛的实践教训。我们将在此毫无保留地分享相关经验，希望能帮你少走一些弯路。
]

#para[
- *Infrastructure*: If pretraining is the cake and post-training is the icing and cherry on top, then infrastructure is the industrial-grade oven. Without it, nothing happens, and if it’s broken, your happy Sunday baking session turns into a fire hazard. Knowledge about how to understand, analyse, and debug GPU clusters is scattered across the internet in various libraries, docs, and forums. This section walks through GPU layout, communication patterns between CPU/GPU/nodes/storage, and how to identify and overcome bottlenecks.
][
- *基础设施支撑*：若将预训练比作蛋糕本体，后训练比作表面的糖霜与点缀的樱桃，那么基础设施就是工业级烤箱 —— 没有它，一切无从谈起；一旦它出现故障，原本愉快的 “周日烘焙时光”（此处喻指模型训练）便会沦为一场安全隐患。关于如何理解、分析与调试 GPU 集群的知识，零散分布在互联网的各类开源库、文档与论坛中。本节将系统梳理 GPU 布局设计、CPU / 显卡 / 节点 / 存储之间的通信模式，以及如何定位并突破性能瓶颈的核心方法。
]


#para[
So where do we even start? Pick the section that you find most exciting and let’s go!
][
那么，我们该从何处着手呢？挑选你最感兴趣的章节，即刻开启探索之旅吧！
]


= Training compass: why → what → how  训练方向罗盘：为何训 → 训什么 → 如何训

#para[
The field of machine learning has an obsessive relationship with optimisation. We fixate on loss curves, model architectures, and throughput; after all, machine learning is fundamentally about optimising the loss function of a model. Yet before diving into these technical details, there’s a more fundamental question that often goes unasked: should we even be training this model?
][
机器学习领域对 “优化” 有着近乎执念的追求。我们执着于损失曲线的走势、模型架构的迭代，以及训练吞吐量的提升 —— 毕竟，机器学习的本质就是对模型损失函数的优化过程。然而，在深入这些技术细节之前，有一个更根本的问题常常被忽略：我们是否真的有必要训练这个模型？
]

#para[
As shown in the heatmap below, the open-source AI ecosystem releases world-class models on a nearly daily basis: Qwen, Gemma, DeepSeek, Kimi, Llama 🪦, Olmo, and the list grows longer every month. These aren’t just research prototypes or toy examples: they’re production-grade models covering an astonishing breadth of use cases from multilingual understanding to code generation and reasoning. Most of them come with permissive licenses and active communities ready to help you use them.
][
如下方热力图所示，开源人工智能生态中，世界级模型的发布几乎达到了每日上新的频率，例如通义千问（Qwen）、杰玛（Gemma）、深度求索（DeepSeek）、智谱清言（Kimi）、 llama 系列、奥尔莫（Olmo）等，而且这份模型清单每月都在持续扩容。这些绝非停留在实验室阶段的原型产品，也不是仅供演示的简易模型 —— 它们均为可投入生产环境的成熟模型，适用场景极为广泛，涵盖多语言理解、代码生成以及逻辑推理等多个领域。其中绝大多数模型都采用宽松型开源许可协议，且拥有活跃的开发者社区，能为使用者提供及时的技术支持。
]


#para[
Which raises an uncomfortable truth: maybe you don’t need to train your own model .
][
这一现象揭示了一个令人难以接受的现实：或许你根本无需自行训练模型。
]

#para[
This might seem like an odd way to start an “LLM training guide”. But many failed training projects didn’t fail because of bad hyperparameters or buggy code, they failed because someone decided to train a model they didn’t need. So before you commit to training, and dive into how to execute it, you need to answer two questions: why are you training this model? And what model should you train? Without clear answers, you’ll waste months of compute and engineering time building something the world already has, or worse, something nobody needs.
][
以这样的方式开启一篇 “大语言模型训练指南”，或许显得有些反常。但许多失败的训练项目，并非源于糟糕的超参数配置或存在漏洞的代码，而是始于一个错误的决策 —— 有人执意要训练一个本无必要的模型。因此，在你下定决心启动训练、深入研究执行方案之前，必须先回答两个核心问题：你为何要训练这个模型？以及，你应当训练什么样的模型？若无法给出清晰答案，你很可能会耗费数月的算力与工程时间，最终要么造出一个业界早已存在的同质化产物，要么更糟 —— 打造出一个无人问津的无用模型。
]

#para[
Let’s start with the why , because without understanding your purpose, you can’t make coherent decisions about anything that follows.
][
我们首先从 “为何训” 入手 —— 因为若无法明确你的训练目标，后续所有决策都将失去连贯性与合理性。
]

#para[
📍About this section

This section is different from the rest of the blog: it’s less about experiments and technical details, more about strategic planning. We’ll guide you through deciding whether you need to train from scratch and what model to build. If you’ve already thought deeply about your why and what, feel free to jump to the Every big model starts with a small ablation chapter for the technical deep-dive. But if you’re uncertain, investing time here will save you a lot of effort later.
][
📍 本节说明

本节与博客其他部分有所不同：它较少涉及实验细节与技术实现，更多聚焦战略规划层面。我们将引导你判断是否需要从零开始训练模型，以及应构建何种类型的模型。若你已深入思考过 “为何训” 与 “训什么” 这两个核心问题，可直接跳转至《所有大模型皆始于小规模消融实验》章节，深入技术细节；但如果你仍有疑虑，在此处投入时间进行战略梳理，后续必将节省大量无谓的精力消耗。
]

== Why: the question nobody wants to answer 为何训：一个无人愿直面的核心问题

#para[
Let’s be blunt about what happens in practice. Someone (if they’re lucky) gets access to a GPU cluster, maybe through a research grant, maybe through a company’s spare capacity, and the thought process goes roughly like this: “We have 100 H100s for three months. Let’s train a model!” The model size gets picked arbitrarily, the dataset gets assembled from whatever’s available. Training starts. And six months later, after burning through compute budget and team morale, the resulting model sits unused because nobody ever asked why.
][
我们不妨直面行业内的真实乱象：某人（若运气好）获得了 GPU 集群的使用权 —— 可能是通过科研资助，也可能是利用公司的闲置算力 —— 其思考过程大致如下：“我们有 100 块 H100 显卡，可用三个月，那就训练个模型吧！” 模型参数规模凭主观臆断敲定，数据集随手拼凑现有资源。训练就此启动。然而六个月后，耗尽了算力预算与团队士气，最终产出的模型却被束之高阁 —— 只因从始至终，没人愿意问一句 “为何要训”。
]

#para[
Here are some reasons why you shouldn’t train a model:
][
以下是无需训练模型的几大核心原因：
]

#grid(
  columns: 2,
  rows: 2,
  gutter: 1em,
  fill: rgb("FEF1ED"),
  rect(stroke: none)[
    #text(weight: 700, size: 1.2em, fill: rgb(237, 83, 80))[We have compute available] \
    #text(size: 0.8em)[That's a resource, not a goal]],
  rect(stroke: none)[ #text(weight: 700, size: 1.2em, fill: rgb(237, 83, 80))[Everyone else is doing it] \
That's peer pressure, not strategy],
  rect(stroke: none)[#text(weight: 700, size: 1.2em, fill: rgb(237, 83, 80))[AI is the future] \
That's a platitude, not a plan],
  rect(stroke: none)[#text(weight: 700, size: 1.2em, fill: rgb(237, 83, 80))[We want the best model possible] \
That's not specific enough to guide decisions],
)

#para[
The allure of “we trained our own model” is powerful, but before investing a lot of time and resources, it makes sense to ask: why do you need to train this model?
][
“自研模型” 的吸引力固然强劲，但在投入大量时间与资源之前，不妨先冷静思考一个问题：你究竟为何需要训练这个模型？
]

#para[
The flowchart below guides the thought process one should go through before starting a big pretraining project. From a technical perspective, you should essentially first find out if there isn’t an existing model that you can either prompt of fine-tune to do the job.
][
下方流程图将引导你在启动大型预训练项目前，完成一套完整的决策思考流程。从技术层面而言，核心原则是：首先需确认是否存在可通过提示词工程或微调适配，就能满足任务需求的现有模型。
]



#para[
There are essentially three common areas where custom pretraining can make sense: you want to do novel research, you have very specific needs for production use-case, or you want to fill a gap in the open model ecosystem. Let’s have a quick look at each:
][
本质上，定制化预训练仅在三类常见场景下具备实际意义：开展创新性研究、面向生产级场景存在高度特定化需求，或是希望填补开源模型生态中的技术空白。以下为各类场景的简要解析：
]

=== Research: what do you want to understand? 你希望探明的问题究竟是什么？

#para()[
There is plenty of research one can do in the LLM space. What LLM research projects have in common is that you normally start with a clearly defined question:
][
大语言模型领域的研究方向极为丰富，但所有相关研究项目均存在一个共性：通常需从一个明确界定的核心问题切入：
]

- #para[Can we scale training on this new optimiser to a 10B+ model? From Muon is Scalable for LLM Training][我们能否将这款新型优化器的训练方案扩展至 100 亿参数以上的模型规模？]
- #para[
Can reinforcement learning alone, without SFT, produce reasoning capabilities? From DeepSeek-R1: Incentivizing Reasoning Capability in LLMs via Reinforcement Learning
][
仅依靠强化学习，不借助有监督微调，能否让模型具备推理能力？
]
- Can we train good small models on purely synthetic textbooks data? From Textbooks Are All You Need
- Can we achieve competitive performance by training on only openly licensed data? From The Common Pile v0.1: An 8TB Dataset of Public Domain and Openly Licensed Text

Making the hypothesis as concrete as possible and thinking about the necessary experiment scale increases the chance of success.

=== Production: why can’t you use an existing model?



#para[

][

]#para[

][

]#para[

][

]#para[

][

]#para[

][

]


#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]



#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]



#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]


#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]


#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]


#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]


#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]


#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]


#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]


#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]


#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]


#para[

][

]

#para[

][

]

#para[

][

]

#para[

][

]

== What: translating goals into decisions




== Super power: speed and data


= Every big model starts with a small ablation

