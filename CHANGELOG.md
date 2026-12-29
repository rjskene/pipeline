# Changelog

## [0.27.4](https://github.com/rjskene/pipeline/compare/v0.27.3...v0.27.4) (2026-12-29)


### Bug Fixes

* **docs:** say where release checks are read and what a red run means ([#1959](https://github.com/rjskene/pipeline/issues/1959)) ([3a35aef](https://github.com/rjskene/pipeline/commit/3a35aef6e4510a9db94a25b2a3c3a0b7c6f571f6))

## [0.27.3](https://github.com/rjskene/pipeline/compare/v0.27.2...v0.27.3) (2026-12-26)


### Features

* check the release before it merges and guard the live config ([#1949](https://github.com/rjskene/pipeline/issues/1949)) ([4f1ea78](https://github.com/rjskene/pipeline/commit/4f1ea78f3407552abe24b08b0951ebe9d1f7f7a3))
* **doctor:** warn when the live plugin of a dogfood host is behind its base ([08b2b9f](https://github.com/rjskene/pipeline/commit/08b2b9f246f203d3271f300c65368816c7aa1259))
* **doctor:** warn when the live plugin of a dogfood host is behind its base ([7925618](https://github.com/rjskene/pipeline/commit/7925618c0083422ac5ae580a77d200e915d9c9cf))


### Bug Fixes

* **cleanup:** an issue is not marked merged after its pull request closed without a merge ([0278648](https://github.com/rjskene/pipeline/commit/02786482fd9a7d6a85a0719c1cc833ab7a4f164f))
* **cleanup:** an issue is not marked merged after its pull request closed without a merge ([597570c](https://github.com/rjskene/pipeline/commit/597570cc09f4949fab5f059d69c46c2a8103d819))
* **dispatch:** no dispatched agent writes the live pipeline.config ([749f988](https://github.com/rjskene/pipeline/commit/749f988f33b7b1651874b1d9ca2adfd6ad8aea29))
* **dispatch:** no dispatched agent writes the live pipeline.config ([5607a5d](https://github.com/rjskene/pipeline/commit/5607a5d5d18f00781b323565dc2e6a0c402c6e7e))

## [0.27.2](https://github.com/rjskene/pipeline/compare/v0.27.1...v0.27.2) (2026-12-25)


### Features

* **dev:** which follow-ups get built, and two more gate files ([46cd701](https://github.com/rjskene/pipeline/commit/46cd7010e3c2e58ce42796bfdd70a4c7a83761b8))
* **dev:** which follow-ups get built, and two more gate files ([f254168](https://github.com/rjskene/pipeline/commit/f2541682d2235ef01247a16dbe174b094485f8e2))
* settle label lists, parked issues and lost open points ([#1932](https://github.com/rjskene/pipeline/issues/1932)) ([9fa8c83](https://github.com/rjskene/pipeline/commit/9fa8c83e231733d0487f2ea711b73162692fdda9))


### Bug Fixes

* **dev:** the merge script notices follow-ups under any heading that names them ([e34ab0b](https://github.com/rjskene/pipeline/commit/e34ab0b54661a602c34b528517bc19babc500b7d))
* **dev:** the merge script notices follow-ups under any heading that names them ([c015626](https://github.com/rjskene/pipeline/commit/c01562630b2f5b42ea9ecd39384fb584e17f3751))
* **dev:** unread follow-ups get an issue that links the review ([7686a91](https://github.com/rjskene/pipeline/commit/7686a910b71b7b8fc62e4f8c0c6272ad4f56e894))
* **dev:** unread follow-ups get an issue that links the review ([e01cac6](https://github.com/rjskene/pipeline/commit/e01cac6b53db91dd4753bfa8a5df2756bebe0d2f))
* **fullsend:** a given-up issue is parked under the first human label ([66e21a4](https://github.com/rjskene/pipeline/commit/66e21a44192906ecd613bed062750bdde839cdec))
* **fullsend:** a given-up issue is parked under the first human label ([de3e44c](https://github.com/rjskene/pipeline/commit/de3e44c7d5ef2215bd26d0ce90ba5180909abc3f))
* **next:** open points survive a lost state file ([ba7b057](https://github.com/rjskene/pipeline/commit/ba7b057c6bf9aaf98deff522ca5a790f47bee3ed))
* **next:** open points survive a lost state file ([20f9fe0](https://github.com/rjskene/pipeline/commit/20f9fe038c7b07a9e719ea1fef296d171b028c90))
* **sim:** results name no home folder, and the grep guard sees more ([cfbaf8a](https://github.com/rjskene/pipeline/commit/cfbaf8a7cc56fe07f85e4e89e84fd7bd7d532bc6))
* **sim:** results name no home folder, and the grep guard sees more ([6e7e272](https://github.com/rjskene/pipeline/commit/6e7e2724e8ea03765a911fcac5fac1205edad900))
* **sim:** the reference test of 1703 counts a refusal made by a hook ([246dc46](https://github.com/rjskene/pipeline/commit/246dc460b817127cfc604bede7c772580c880931))
* **sim:** the reference test of 1703 counts a refusal made by a hook ([73d039b](https://github.com/rjskene/pipeline/commit/73d039b30a7717a6d32d2c2bc892e2dd0c6c8e87))
* **status:** label settings may be lists, and a refused call is not worked around ([fea78ce](https://github.com/rjskene/pipeline/commit/fea78ceb2cc358ef30a369b6b354b0314366d62e))
* **status:** label settings may be lists, and a refused call is not worked around ([c24ec54](https://github.com/rjskene/pipeline/commit/c24ec54762f03a405bddee19430c16b50b9108c0))

## [0.27.1](https://github.com/rjskene/pipeline/compare/v0.27.0...v0.27.1) (2026-12-24)


### Features

* **dev:** only a finding with a consequence blocks a merge ([771f0b1](https://github.com/rjskene/pipeline/commit/771f0b17af17a133aaa1c26f055017c957beedf3))
* **dev:** only a finding with a consequence blocks a merge ([a5ebc87](https://github.com/rjskene/pipeline/commit/a5ebc87bd3986dc5f2722f9ff9ff909dd9f169db))
* **doctor:** both doctors warn about an old gh ([1d1f3cb](https://github.com/rjskene/pipeline/commit/1d1f3cbd2a1d10c93e618e9a1860afeb09943248))
* **doctor:** both doctors warn about an old gh ([68f3a8e](https://github.com/rjskene/pipeline/commit/68f3a8e8a9aa35d9cf56aeea43ec4bd4e2bebf76))
* **hooks:** the test-timeout hook sets the limit instead of rejecting ([b53654d](https://github.com/rjskene/pipeline/commit/b53654dc0b45079000311e322fc9f03d726d11c7))
* **hooks:** the test-timeout hook sets the limit instead of rejecting ([51865d3](https://github.com/rjskene/pipeline/commit/51865d3727920cfd9f4e462b7dfd3d8afe7ced8a))
* **next:** keep the tries of a check loop that ends green ([ecdd7c4](https://github.com/rjskene/pipeline/commit/ecdd7c4656b050d1642c545ae8beda7ba747b45e))
* **next:** keep the tries of a check loop that ends green ([77fd668](https://github.com/rjskene/pipeline/commit/77fd6682ced19c4e7b4bb274124d20e11b4b399d))
* **next:** the acceptance agent and the executor carry a tool list ([d524bef](https://github.com/rjskene/pipeline/commit/d524bef0e004dada59163607987ba0f0e772bdaf))
* **next:** the acceptance agent and the executor carry a tool list ([7df26f5](https://github.com/rjskene/pipeline/commit/7df26f52cec836cfacdf1d891c5088bb75a52501))
* **next:** the doctor names the settings the hooks read otherwise ([6616619](https://github.com/rjskene/pipeline/commit/66166198df68789683de74854b872582284b8e5e))
* **next:** the doctor names the settings the hooks read otherwise ([1b6e4df](https://github.com/rjskene/pipeline/commit/1b6e4dfff9423af56a22c71281210db2c913d4b4))
* **sim:** add the driver, the arms, the grades and the comparison ([1850fea](https://github.com/rjskene/pipeline/commit/1850fea5672762db17a8e2698ff183ec7f7c90a0))
* **sim:** add the first five replay fixtures ([327edab](https://github.com/rjskene/pipeline/commit/327edab32bfb60b7f259b68523e18d478322061e))
* **sim:** add the fixture format, ten solutions and their validity test ([8828840](https://github.com/rjskene/pipeline/commit/88288405c2a484950abcbe188d6a9fe2ffc8baae))
* **sim:** add the four outcome fixtures ([a381944](https://github.com/rjskene/pipeline/commit/a38194426d8ac72ad70cb7774c3017e07578edec))
* **sim:** add the harvest tool ([b9a8dff](https://github.com/rjskene/pipeline/commit/b9a8dff57b676bff8943871aafde07c1787fd78d))
* **sim:** runs without the user's instructions, on pinned models ([f995dbd](https://github.com/rjskene/pipeline/commit/f995dbd870342ebb3099ab4430adb89e8fa87c24))
* **sim:** runs without the user's instructions, on pinned models ([18562cb](https://github.com/rjskene/pipeline/commit/18562cbcafa45b37fdddc7598195d4e87b7d88a5))
* **sim:** SP1 fixture format, solutions and validity test ([65662da](https://github.com/rjskene/pipeline/commit/65662da16e3e6a3524f12ee77c7fe731bb70bee4))
* **sim:** SP2 harvest tool ([fc12fde](https://github.com/rjskene/pipeline/commit/fc12fde97d40e6d690de2230f63e358f3bb0bbe0))
* **sim:** SP3 first replay fixtures ([3ed2a36](https://github.com/rjskene/pipeline/commit/3ed2a36a56564aefee42284e7dbbe5024dca8883))
* **sim:** SP3 fixture bodies in the pipeline-next format ([c7564ff](https://github.com/rjskene/pipeline/commit/c7564ff8a1d0cecf394ed0a49db0be59d5804f38))
* **sim:** SP4 driver, arms, measures and report ([917fca3](https://github.com/rjskene/pipeline/commit/917fca3cf2caae7e74bacb40c3f771027876b044))
* **sim:** SP5 outcome fixtures ([94415e3](https://github.com/rjskene/pipeline/commit/94415e3a2086e19329983826c1f910a1c85b806c))
* **sim:** tokens by kind, blocked calls and old reads in a result ([efffed4](https://github.com/rjskene/pipeline/commit/efffed4c274d248dda135f063188513eda7a236e))
* **sim:** tokens by kind, blocked calls and old reads in a result ([753ca52](https://github.com/rjskene/pipeline/commit/753ca528d9bd946a4709dcd74ba488c29c67fe04))
* **sim:** write the ten fixture bodies in the pipeline-next issue format ([5da878c](https://github.com/rjskene/pipeline/commit/5da878c0f3e17a499f59536940bcae5f7cebb7ad))
* tighten the hooks and the pipeline-next agents ([#1905](https://github.com/rjskene/pipeline/issues/1905)) ([3a9ab7c](https://github.com/rjskene/pipeline/commit/3a9ab7c7bd590a2af09bfa5af139a691acd02e26))


### Bug Fixes

* close five leftovers in the pipeline's scripts and skill texts ([a402e98](https://github.com/rjskene/pipeline/commit/a402e9802984cfc8e80c959e65901bfb5a8b689a))
* **dev:** the merge script says when it could not read the follow-ups ([8681afe](https://github.com/rjskene/pipeline/commit/8681afee5a1aec4a38e530b3f11f32bfddabe75d))
* **dev:** the merge script says when it could not read the follow-ups ([3387590](https://github.com/rjskene/pipeline/commit/338759027cff4226790f73073711b34c5cb0a592))
* **enforce-base-branch:** see the alias, commands in substitutions, and a broken line ([c63533f](https://github.com/rjskene/pipeline/commit/c63533faf3c3044b1c97d4246526b3759386a0ef))
* **hooks:** a config value ends where bash ends it ([a6f21be](https://github.com/rjskene/pipeline/commit/a6f21be9a98cebdb5dbaa4efbbf22ab79e25c01d))
* **hooks:** a config value ends where bash ends it ([2fa1402](https://github.com/rjskene/pipeline/commit/2fa1402fa764e876db55ad8b1a52d950af318b00))
* **hooks:** a heredoc whose end shares its line with the end of the substitution ([22b7428](https://github.com/rjskene/pipeline/commit/22b7428fc6e378f5a7cac3247e7c42233cceec50))
* **hooks:** an export line in the config is skipped again ([6c898de](https://github.com/rjskene/pipeline/commit/6c898dedea368ebf86d9c09c3b7b37d81451091b))
* **hooks:** base-branch hook reads the remaining command forms ([4aafc2a](https://github.com/rjskene/pipeline/commit/4aafc2ae1f1bcbf0257ff2905fcfb02417e6e0eb))
* **hooks:** base-branch hook reads the remaining command forms ([d4879ba](https://github.com/rjskene/pipeline/commit/d4879baf6c3dc4a8dd128841797cc46d3aad8c09))
* **hooks:** case text in a heredoc body no longer counts as an open case ([a8d0516](https://github.com/rjskene/pipeline/commit/a8d0516dbf1dc1c296a4e3389e77a50b17f10aa7))
* **hooks:** close three gaps in the base-branch hook and one in pipeline-next's start ([f1427cf](https://github.com/rjskene/pipeline/commit/f1427cf63215d9449b33bef86cc26f47b80b2890))
* **hooks:** the limit is set only where the rest of the call comes back equal ([263f555](https://github.com/rjskene/pipeline/commit/263f5554a15c901e0ac017c66561e20d793b1f2b))
* **merge:** the merge names the commit it checked ([edc4cb4](https://github.com/rjskene/pipeline/commit/edc4cb45eb234438a29d04443a41b418365f3baa))
* **merge:** the merge names the commit it checked ([bfa5c30](https://github.com/rjskene/pipeline/commit/bfa5c301522d2c2f9c90809e30454b1e3d2efc7d))
* **next:** a corrected title counts as work when the agent left no record ([ab06582](https://github.com/rjskene/pipeline/commit/ab06582cffd24144644beab3fffd540e55e38d39))
* **next:** a lost title job goes out again with its own report ([baa5aa7](https://github.com/rjskene/pipeline/commit/baa5aa7ad5f3a9fe315af59229ce36bb3879884f))
* **next:** an instruction does not count as a refusal ([354aa86](https://github.com/rjskene/pipeline/commit/354aa86b7c7edb0e1285c678bf76c7d3c288061e))
* **next:** an instruction does not count as a refusal ([b045c26](https://github.com/rjskene/pipeline/commit/b045c2671206ff2d11ee73b35f15d3b98310a821))
* **next:** an open point is a problem of the base alone ([3d1748b](https://github.com/rjskene/pipeline/commit/3d1748bb813c7c2bb37cd994bc86a281899a9edc))
* **next:** four gaps a stage agent could slip through ([2894890](https://github.com/rjskene/pipeline/commit/28948908ead3f694c28666c62e6239abdb035838))
* **next:** four gaps a stage agent could slip through ([ce17468](https://github.com/rjskene/pipeline/commit/ce17468fff26e204ecab3c0f9bee20b00f51cc14))
* **next:** notice lost quotes wherever the number sign stands ([d50571a](https://github.com/rjskene/pipeline/commit/d50571ad95c786298be655663e265da587963795))
* **next:** the doctor shows no value that can hold a secret ([9e4b067](https://github.com/rjskene/pipeline/commit/9e4b0678a80d99e0eaf5eb102d5033833274e1db))
* **next:** the doctor tells an empty setting from a missing one ([32709fb](https://github.com/rjskene/pipeline/commit/32709fba1cb55da0515f1a1406e6a559b0476591))
* **next:** the evaluator has a text followed when only the text calls the code ([e4349d1](https://github.com/rjskene/pipeline/commit/e4349d1f95540011e5957e1d3f953b00f4749a94))
* **next:** the evaluator has a text followed when only the text calls the code ([5ea2659](https://github.com/rjskene/pipeline/commit/5ea2659514def6e46f0950b4a84be8d2a3e381b8))
* **next:** the evaluator tells a sentence from a behavior and names what it leaves open ([48a28dd](https://github.com/rjskene/pipeline/commit/48a28ddc53b8128753b83804a437f3b474eaa212))
* **next:** the evaluator tells a sentence from a behavior and names what it leaves open ([60f2b4e](https://github.com/rjskene/pipeline/commit/60f2b4eb2e01eec24bca119c140fd2ac5e46328e))
* **next:** the evaluator's helper agents do a dry run ([31e44a4](https://github.com/rjskene/pipeline/commit/31e44a4e8e0547519c9b0a7bb46af91b4cce04e6))
* **next:** the evaluator's helper agents do a dry run ([a3265b6](https://github.com/rjskene/pipeline/commit/a3265b649b42a862d1fa85b627f8feaf3def39c9))
* **next:** the run's summary names open points ([4d35a63](https://github.com/rjskene/pipeline/commit/4d35a632e6bc621f2f519ae2dd4a6bf1e9ccc534))
* **next:** the run's summary names open points ([c49e0e7](https://github.com/rjskene/pipeline/commit/c49e0e70070be32f700e33f6b5a5f7a1f03da05e))
* **next:** the title check leaves the executor's head alone ([abfde63](https://github.com/rjskene/pipeline/commit/abfde63ae066a3f89a454170e28e41c3901caf87))
* **plan-issue:** search for blast-radius callers whatever their case ([ed0c17d](https://github.com/rjskene/pipeline/commit/ed0c17d774e08bd8cd9ccc8a4b83dacfc088fdcf))
* **run-test-suite:** keep the leak guard quiet about other sessions' claude/* worktrees ([381781a](https://github.com/rjskene/pipeline/commit/381781af1585f719c0ebca31bdb607a0f2dc8d1d))
* **scripts:** a tracked path with a bracket in it counts as a path ([6d19039](https://github.com/rjskene/pipeline/commit/6d19039bca0e7d5654817605c26bf88570680bb3))
* **scripts:** a tracked path with a bracket in it counts as a path ([87a22da](https://github.com/rjskene/pipeline/commit/87a22dab68126fe38c337cad610231bad9971baa))
* **scripts:** the campaign planner takes a bracket path as a name ([4e1fdbf](https://github.com/rjskene/pipeline/commit/4e1fdbfe2812d7822e2f132e73e22c36ef571950))
* **sim:** a regression case may sit in any case file ([e9d3497](https://github.com/rjskene/pipeline/commit/e9d3497cc4fcca81b903807ae6ee618c1cb1d176))
* **sim:** a regression case may sit in any case file ([6de132c](https://github.com/rjskene/pipeline/commit/6de132c85a241fdf81195776911aba80c3d6a1f6))
* **sim:** a replay base carries its patch, and a red base starts no session ([3def25d](https://github.com/rjskene/pipeline/commit/3def25d87666386eb27173088b915fb7c1d072a3))
* **sim:** a replay base carries its patch, and a red base starts no session ([ef36a0b](https://github.com/rjskene/pipeline/commit/ef36a0b080cb0d68e9f31c5fb75864b961441203))
* **sim:** a sandbox without old solutions for the baseline ([0b5bee8](https://github.com/rjskene/pipeline/commit/0b5bee84bb85a1d91f89c761945d3dee46f033ef))
* **sim:** a sandbox without old solutions, and results that name CLI and models ([7610424](https://github.com/rjskene/pipeline/commit/7610424e94d5455bed47ed4b3f27db560d593cb7))
* **sim:** close the gaps the suite reviews noted ([ba79fb8](https://github.com/rjskene/pipeline/commit/ba79fb87479f468e5fb299406c987af47560ba0a))
* **sim:** close the gaps the suite reviews noted ([561b394](https://github.com/rjskene/pipeline/commit/561b394966217bd962f1a36c12cb6d7d7211b568))
* **sim:** let only one process hold the sandbox's lock on Ubuntu 26.04 ([b5e1325](https://github.com/rjskene/pipeline/commit/b5e1325cfba32489c523f2dbb2d1e3e02bf9b49a))
* **sim:** no security keyword in passing in two issue bodies ([14376fd](https://github.com/rjskene/pipeline/commit/14376fd20b6be70b401a94f8bba04298bd38fbd9))
* **sim:** reference tests judge content, not form ([247551b](https://github.com/rjskene/pipeline/commit/247551b1f270b2cc497b1e0b8588d7a3e0a1eed8))
* **sim:** reference tests judge content, not form ([9755504](https://github.com/rjskene/pipeline/commit/97555044556485607337c60e528b2ca9601e3a42))
* **sim:** the flaky-test fixture judges the case, not its words ([45595db](https://github.com/rjskene/pipeline/commit/45595dbcba03eed52883ab150b1742006a6adb6b))
* **sim:** the reference tests of 01, 05 and 09 hold for the inputs of the review ([40a05c9](https://github.com/rjskene/pipeline/commit/40a05c9bca2aaec484f38989188ce392c5d82ca7))
* **sim:** the replay bases let CI read a pull request's files ([b4e17fb](https://github.com/rjskene/pipeline/commit/b4e17fbb92d4e7c0f7b644d622d145b499217720))
* **sim:** the replay bases let CI read a pull request's files ([1e37250](https://github.com/rjskene/pipeline/commit/1e37250a2c4a296292146cead984ac9f774be34c))
* **sim:** the sandbox's assertions hold on a busy machine ([113540b](https://github.com/rjskene/pipeline/commit/113540bdb6837b29bf4d3f9f1449da07e990d463))
* **sim:** the sandbox's assertions hold on a busy machine ([c9b6578](https://github.com/rjskene/pipeline/commit/c9b65787c82ad2233eb0d48c67e8e543529066e1))
* **sim:** wait for the check of a replay base just pushed ([c0b6bda](https://github.com/rjskene/pipeline/commit/c0b6bdae94e77e68187285bff8e78b47d92e1cf7))
* **trust:** a file or branch name is not taken for the comments option ([c5fc1db](https://github.com/rjskene/pipeline/commit/c5fc1dbf8515ceb505b39edaa51b2e4d113fafae))
* **trust:** a second --json is read, and a list of human labels works ([788a689](https://github.com/rjskene/pipeline/commit/788a6891fda342365eb7bfcdbaf1ddbe6f61f4ab))
* **trust:** a second --json is read, and a list of human labels works ([5009166](https://github.com/rjskene/pipeline/commit/5009166cf7ccddbd9fb0299d7139c16acca68ab0))
* **trust:** the comments option is refused, and a failed opener read labels nothing ([1fc4b4c](https://github.com/rjskene/pipeline/commit/1fc4b4c077def9c5eaf2a24fd39a79bcdcaad176))
* **trust:** the comments option is refused, and a failed opener read labels nothing ([24f8629](https://github.com/rjskene/pipeline/commit/24f8629cb14edf52871cb5209b0a9529b9b9d594))
* **trust:** the comments option is seen wherever the shell and gh see it ([d8b6545](https://github.com/rjskene/pipeline/commit/d8b654524f506191243b317c42a7dcd5208db6d8))
* **trust:** the plan evaluation posts nothing on an opener it could not read ([055d35f](https://github.com/rjskene/pipeline/commit/055d35fc92663674b38f59ddf1b873f81a7102c7))
* **trust:** the plan evaluation posts nothing on an opener it could not read ([e37ce80](https://github.com/rjskene/pipeline/commit/e37ce80f0e87ecc8057d8c0cb09c2c76bff84326))
* **usage-gate:** load pipeline.config in the resume prompt's gate call ([cc956d1](https://github.com/rjskene/pipeline/commit/cc956d14b1e9ae82ed657668256220df407ca757))
* **verify-execute-completion:** find an issue's pull request by its branch and closing line ([b931dfb](https://github.com/rjskene/pipeline/commit/b931dfbb44d4423623ff187964706e78c392ec0d))

## [0.27.0](https://github.com/rjskene/pipeline/compare/v0.26.2...v0.27.0) (2026-12-23)


### Features

* add the pipeline-next plugin and next-branch routing ([#1825](https://github.com/rjskene/pipeline/issues/1825)) ([c8cd089](https://github.com/rjskene/pipeline/commit/c8cd089f09fbf136c19e2ac79b7fddddc087c36a))
* **derive-pr-title:** prefer an explicit --summary over the issue title ([#1766](https://github.com/rjskene/pipeline/issues/1766)) ([1e314eb](https://github.com/rjskene/pipeline/commit/1e314ebac71ccdf4d83e7423b26312d3c2268049))
* **dev:** accept a model or effort changed by hand ([ad3ccc9](https://github.com/rjskene/pipeline/commit/ad3ccc9256eec8090faf349de2ad6333b577284a))
* **dev:** accept a model or effort changed by hand ([0e48d05](https://github.com/rjskene/pipeline/commit/0e48d059da39e36839a13787e819963b27c18ece))
* **dev:** check a brief the lead sends by message ([7d0ec4e](https://github.com/rjskene/pipeline/commit/7d0ec4e3ebfb88fdc4adcc5cd4d652cb10704d95))
* **execute-issue-plan:** forward --summary from the pre-PR helper ([#1766](https://github.com/rjskene/pipeline/issues/1766)) ([a141014](https://github.com/rjskene/pipeline/commit/a1410147ce14ac64a35d31bb09cace561885b4c2))
* **headless:** close the remaining halt paths: plan-stage Stop coverage, campaign entry, requirement-ambiguity default with an Assumptions log, ask-tool block ([1b1b64f](https://github.com/rjskene/pipeline/commit/1b1b64f4b5c62061940dbfa5c1a190f0ea06a816))
* **headless:** deny AskUserQuestion under PIPELINE_HEADLESS ([c0dee19](https://github.com/rjskene/pipeline/commit/c0dee19ea5a21822413aa077f650f3957d7365f8))
* **headless:** requirement-ambiguity default with an Assumptions log ([5ca0180](https://github.com/rjskene/pipeline/commit/5ca0180e33642fd4761a68ae169254f0f087857a))
* **headless:** Stop guard covers plan stages and the campaign entry ([82a697d](https://github.com/rjskene/pipeline/commit/82a697d5b60f427acd3fe0859bf1094406edd54f))
* **next:** a block-merge script that changes nothing ([ab4c43d](https://github.com/rjskene/pipeline/commit/ab4c43dc2988984295db95e3f5b8cc60ba21f779))
* **next:** a run summary lists the dispatches that did not match ([5b88b5a](https://github.com/rjskene/pipeline/commit/5b88b5ab9836294de3c1da40fcfd6f753ba8f784))
* **next:** build script, copies and replacements for pipeline-next ([5d394c7](https://github.com/rjskene/pipeline/commit/5d394c7aae04591aa536644cb1a023f37f47c49e))
* **next:** config example, setting-name and word-budget tests ([b061915](https://github.com/rjskene/pipeline/commit/b061915c99eab5d2bc37a2bb09985fef98cd5424))
* **next:** consolidate skill ([494ba49](https://github.com/rjskene/pipeline/commit/494ba49d8c2cf832ad075135fe8062968ef2c731))
* **next:** create-issues skill ([fbe6b56](https://github.com/rjskene/pipeline/commit/fbe6b567c3829721b4dd431987d25df757290cd7))
* **next:** executor works from its worktree and its brief file ([fc2c65a](https://github.com/rjskene/pipeline/commit/fc2c65a5d4311b0ed17bb0577043d81f95ee1928))
* **next:** guard on what a stage agent may run ([ebc22ae](https://github.com/rjskene/pipeline/commit/ebc22ae06f45ba508e2a01669396cc72a570fc26))
* **next:** intake script, with the requeue of a parked issue ([2f52e87](https://github.com/rjskene/pipeline/commit/2f52e8791cb8e23b582244f00c1eb6140cf7f9c2))
* **next:** issue body contract and its validator ([0edc1a0](https://github.com/rjskene/pipeline/commit/0edc1a0abc89e4b98fdb873758b739606732a91a))
* **next:** issue brief from trusted text only ([19e26a8](https://github.com/rjskene/pipeline/commit/19e26a822601822c8d3189a5418292743d8cbf76))
* **next:** next-check.sh, the check of an executor's worktree ([57594a9](https://github.com/rjskene/pipeline/commit/57594a994a38cee5561d60944594d970d4206745))
* **next:** next-doctor.sh and the doctor skill ([d2957f2](https://github.com/rjskene/pipeline/commit/d2957f231f504adf89db92f0dc012ef3043cb87f))
* **next:** next-eval-fix-check.sh, the evaluator's fix allowance ([9eaa822](https://github.com/rjskene/pipeline/commit/9eaa822aab7885d79faa9e86b4e89a6b3ff65a9e))
* **next:** next-init.sh, the init skill and the labels ([5bf019b](https://github.com/rjskene/pipeline/commit/5bf019b878dc8eac1e8ded346ed68694971cb35b))
* **next:** next-lock.sh records and verifies the lock on acceptance tests ([5e8ded0](https://github.com/rjskene/pipeline/commit/5e8ded074c0c1041bb7b722c9ebe3d090e4a370e))
* **next:** next-post-eval.sh turns pr-eval's report into the verdict ([89abca9](https://github.com/rjskene/pipeline/commit/89abca99974bdcc3d42600f9bff2de1bd0b8edca))
* **next:** next-pr-eval-context.sh, the rules from the base branch and the rest as data ([ee32a48](https://github.com/rjskene/pipeline/commit/ee32a48786fed1b542c6bf2ba964c5204d28c902))
* **next:** next-step.sh drives a run from intake to merge ([3334a78](https://github.com/rjskene/pipeline/commit/3334a782d7d486c1a434ee6ef6a35611cc5cf8c0))
* **next:** next-verify-executor.sh, the proof that an executor finished ([bfe4cc6](https://github.com/rjskene/pipeline/commit/bfe4cc695e6a0d5b8b50f09c9e065fe4b975fb8b))
* **next:** next-waves.sh plans legs and waves ([2e6e050](https://github.com/rjskene/pipeline/commit/2e6e050b468c4bee39ec9efdfabe38a24be75146))
* **next:** one resolver for the model and effort of each role ([a86f9a9](https://github.com/rjskene/pipeline/commit/a86f9a93950496e0bff1b74279af26852a4d47b5))
* **next:** plain names for changed locked files, and a repro without an issue is recorded ([30fe8f0](https://github.com/rjskene/pipeline/commit/30fe8f0c33eefae4bd3b575b49b9ca84161b244c))
* **next:** refuse a dispatch prompt that keeps the DISPATCH prefix ([b50189c](https://github.com/rjskene/pipeline/commit/b50189cf191521836f66649f35209133ad5f08e7))
* **next:** register the agent guard ([9798179](https://github.com/rjskene/pipeline/commit/9798179555aec2195190d1ed55a99eaddecf2e41))
* **next:** repro skill and agent ([fdf09df](https://github.com/rjskene/pipeline/commit/fdf09dfa2633469b9fe88006709396182bd842b9))
* **next:** run and status skills ([509ac4c](https://github.com/rjskene/pipeline/commit/509ac4c4e66d85b561642a9df91cb57a235f30ec))
* **next:** show the runs and the issues by stage ([f3c76bc](https://github.com/rjskene/pipeline/commit/f3c76bc1b5a70ffd189612fc93baa80a12c21de6))
* **next:** the acceptance agent ([adb2b5e](https://github.com/rjskene/pipeline/commit/adb2b5e8b2ac100394ae78a14d7a0a9868aa2cfa))
* **next:** the check on stop and the dispatch record ([e634afc](https://github.com/rjskene/pipeline/commit/e634afcf1e43f11a040a619e33ac418d1b71a16c))
* **next:** the executor agent ([b0b60d2](https://github.com/rjskene/pipeline/commit/b0b60d289326150043666371028b10df10744f49))
* **next:** the merge gate wrapper ([b4216b6](https://github.com/rjskene/pipeline/commit/b4216b67904932a09cc7aba3a5a648b2717f4aed))
* **next:** the merge loop's new helper has nothing to do here ([5547e59](https://github.com/rjskene/pipeline/commit/5547e59c61030cb74bb65c4ab774ded0de87d032))
* **next:** the pr-eval agent ([74fb40d](https://github.com/rjskene/pipeline/commit/74fb40dcb7f10b9af7c568a91fcc48be38cdeb27))
* **next:** the run guard and the no-ask hook ([bf56858](https://github.com/rjskene/pipeline/commit/bf56858183b0d8295993a0eede3e041f6f1fcf1f))
* **next:** the stop hook records a blocked stop as a denial ([35aad34](https://github.com/rjskene/pipeline/commit/35aad34ad8e1b9c2f4a011ddbc93170b3612fca9))
* **next:** WP1 packaging, init and doctor ([817d574](https://github.com/rjskene/pipeline/commit/817d574dfdd83411908c77fa7dc34a6f9888f490))
* **next:** WP2 roles and routing table ([cf7eb00](https://github.com/rjskene/pipeline/commit/cf7eb00f7047a192e6e10689342fa5e1867bf11e))
* **next:** WP3 authoring ([c368049](https://github.com/rjskene/pipeline/commit/c368049e4f12d66e14ddef5d59f4ff7f484d2042))
* **next:** WP4 acceptance and lock ([57839da](https://github.com/rjskene/pipeline/commit/57839daeae4af34db0b6d3f0e75a2a67e44f43a8))
* **next:** WP5 execute and check loop ([ce8e385](https://github.com/rjskene/pipeline/commit/ce8e38568a6ff0f6d01bff6738d0e5d5b3e651bf))
* **next:** WP6 PR evaluation and gate ([782f082](https://github.com/rjskene/pipeline/commit/782f082b30814cacb283be47960d86dc1bb53618))
* **next:** WP7 run orchestration and status ([00dca4f](https://github.com/rjskene/pipeline/commit/00dca4ff4f186364572b4b94863b176a167051dc))
* **tests:** run-test-suite.sh accepts --changed-only with --chunk ([#1763](https://github.com/rjskene/pipeline/issues/1763)) ([e3af601](https://github.com/rjskene/pipeline/commit/e3af601eef8957e9268d1d2f3389a95b00251e8c))


### Bug Fixes

* **checks:** ci-pending leaves the full suite to PR CI ([#1763](https://github.com/rjskene/pipeline/issues/1763)) ([e2e85e4](https://github.com/rjskene/pipeline/commit/e2e85e4dcd8eec38b0c47d245bc624110663f4a3))
* **ci:** fail the release back-sync on a rejected push and push with a deploy key ([c0c96a3](https://github.com/rjskene/pipeline/commit/c0c96a3dd47904c8f313d003d986291357dac5d6))
* **ci:** run the test suite on every diff, skill and docs text included ([3cb5d80](https://github.com/rjskene/pipeline/commit/3cb5d80b354ac086cc917dfa1626f0e558127fe4))
* **ci:** run the test suite on every diff, skill and docs text included ([#1762](https://github.com/rjskene/pipeline/issues/1762)) ([0d3b8b6](https://github.com/rjskene/pipeline/commit/0d3b8b678e85e1ccc0a19692d20f169132f1dbe5))
* **derive-pr-title:** source the title regex from check-conventional-title.sh ([#1766](https://github.com/rjskene/pipeline/issues/1766)) ([ade22bc](https://github.com/rjskene/pipeline/commit/ade22bca4b2f9ef398f8266d4079b482b2fd38ad))
* **derive-pr-title:** take an explicit delivered-change summary for PR titles and share one title regex ([98e4a67](https://github.com/rjskene/pipeline/commit/98e4a67007f4b5125138c5594b397fdfac47c15b))
* **enforce-test-timeout:** accept &gt;| and quoted log targets, detect test runs in command substitution, say the whole call was denied ([96b755a](https://github.com/rjskene/pipeline/commit/96b755adbf06f0837888b407580c10a6255d7233))
* **evaluate-issue-pr-fetch-plan:** read the evaluation's own verdict, not a quoted Revise line ([1e95ce1](https://github.com/rjskene/pipeline/commit/1e95ce1bcf948a2e7c40153479e26f058f1f3e43))
* **evaluate-issue-pr-fetch-plan:** read the verdict line of the plan evaluation itself, not a quoted Revise line ([830c925](https://github.com/rjskene/pipeline/commit/830c925ad098c4a3017d2740fd4b6fdc70e3906f))
* **evaluate-issue-pr-fetch-plan:** surface plan-eval Recommendations on an Approve verdict ([45e8e33](https://github.com/rjskene/pipeline/commit/45e8e3364b9e9baaa6e4203a5f000e295a673941))
* **evaluate-issue-pr-fetch-plan:** surface plan-eval Recommendations on an Approve verdict ([faa38ed](https://github.com/rjskene/pipeline/commit/faa38edde4b9d488e1401304ba47f2f92e4ec5ae))
* **execute-issue-plan:** pass the delivered-change summary to the PR title ([#1766](https://github.com/rjskene/pipeline/issues/1766)) ([8479587](https://github.com/rjskene/pipeline/commit/847958780af45876309a20bd4d2596ffe1d1287b))
* **gate:** keep the pull request of an issue labelled next off the base branch ([1377747](https://github.com/rjskene/pipeline/commit/1377747973abececfda0275a68e2bf9508d3650e))
* **gate:** keep the pull request of an issue labelled next off the base branch ([589704f](https://github.com/rjskene/pipeline/commit/589704f98c10565bb79e7e673caeb334eeb215c5))
* **gate:** never merge on labels that could not be read ([cef02fc](https://github.com/rjskene/pipeline/commit/cef02fc73374eb160e1f6742aaffd068158d14c5))
* **gate:** never merge on labels that could not be read ([e5ef2c1](https://github.com/rjskene/pipeline/commit/e5ef2c108bb1f7c8446cf8c36ceaa14749ab0f94))
* **headless:** spell the slate regex with whole namespaced command names ([baa0f20](https://github.com/rjskene/pipeline/commit/baa0f20471cfbb3335565b4e6b45f0205054d776))
* **hooks:** accept &gt;| log targets in the backgrounded test-run exemption ([#1764](https://github.com/rjskene/pipeline/issues/1764)) ([94b66fb](https://github.com/rjskene/pipeline/commit/94b66fbe3e7894ea7c53ef06bd5a863b6820d16f))
* **hooks:** accept the next branch as a pull request base ([4fccfff](https://github.com/rjskene/pipeline/commit/4fccfff863191c522fa844ae50a35f26b06b36bf))
* **hooks:** accept the next branch as a pull request base, up to the merge ([0d615b5](https://github.com/rjskene/pipeline/commit/0d615b51527be6047991d24d46b1d008142aed63))
* **hooks:** detect test runs inside command substitution ([#1764](https://github.com/rjskene/pipeline/issues/1764)) ([00eb63d](https://github.com/rjskene/pipeline/commit/00eb63de37c81e90c34a7f0c1959fb0b455929d6))
* **hooks:** hold the short flag -B to the accepted base branches ([f52320e](https://github.com/rjskene/pipeline/commit/f52320e28d7bff255de74332e50ced2c25ef8941))
* **hooks:** read every -B and --base of a command that cannot be parsed ([cd192bb](https://github.com/rjskene/pipeline/commit/cd192bbefe22ca35b3098cef59767cf66eecdd47))
* **hooks:** read quoted config values with inline comments; share headless() ([cb277e0](https://github.com/rjskene/pipeline/commit/cb277e04060c8cb12c6227de07a21ec614e380be))
* **hooks:** say the whole call was rejected in the test-timeout denial ([#1764](https://github.com/rjskene/pipeline/issues/1764)) ([bf1b8ae](https://github.com/rjskene/pipeline/commit/bf1b8ae869b0dfef9853bcf9b8e113565cffe1bd))
* **merge-loop:** clear the loop-applied manual-merge label after a later Approved round, and fix the no-verdict message ([51254d4](https://github.com/rjskene/pipeline/commit/51254d49422ee7b9a16bef0b4e90a11cdb308237))
* **merge-loop:** clear the loop-applied manual-merge label after a newer Approved evaluation ([afc7913](https://github.com/rjskene/pipeline/commit/afc7913f4318bcc6835c8843b0cd54f31bb4a661))
* **merge-loop:** mark a loop-applied manual-merge label and describe the expected verdict line ([a853dfb](https://github.com/rjskene/pipeline/commit/a853dfbb5d5651bf491a283038756d19a9135870))
* **next:** a gate that cannot read the pull request is tried again, and says so when it parks ([b3f8e80](https://github.com/rjskene/pipeline/commit/b3f8e800fb5797a4b8dd73d699420c631465dec5))
* **next:** a pull request from a fork gets no verdict and does not pass the gate ([4edbddc](https://github.com/rjskene/pipeline/commit/4edbddc6f652f6262acff0745a800183fc39a79a))
* **next:** a pull request GitHub shows late is waited for, not blocked for good ([9309199](https://github.com/rjskene/pipeline/commit/930919983d6afbe28aa7626e098ae109eab07843))
* **next:** a question mark behind a file name is no pattern ([bb0dc2c](https://github.com/rjskene/pipeline/commit/bb0dc2c6796d6d90bf804c8edae4123e46feda50))
* **next:** a run begins only when it is asked for, and the review's other two findings ([27eeda9](https://github.com/rjskene/pipeline/commit/27eeda9e52c819f20305f770f70c1e385837452b))
* **next:** an issue whose verdict cannot be withdrawn is parked and no longer holds up the run ([2ce0964](https://github.com/rjskene/pipeline/commit/2ce0964f469106245a4e45d97addd13757c9c111))
* **next:** compare the paths a body names with those the run reads ([c33940b](https://github.com/rjskene/pipeline/commit/c33940b0f575e08baf14f803a75bd494d0779b4e))
* **next:** correct the caps and the doctor's scope in the docs ([0463f55](https://github.com/rjskene/pipeline/commit/0463f5567603dbf1bdf52fb1727c21a8e2538625))
* **next:** create-issues reads only issues that a trusted opener wrote ([0c882e0](https://github.com/rjskene/pipeline/commit/0c882e0d660ba52dbc8962d81b5b484d02b89db0))
* **next:** doctor checks the five settings, and WP1's tests hold for later packages ([e91f7e5](https://github.com/rjskene/pipeline/commit/e91f7e56c1e7b9ee07bfd64ddf8b2a9c22009964))
* **next:** find the dispatch line when queued messages come before the prompt ([9617ce9](https://github.com/rjskene/pipeline/commit/9617ce97fee902bc4ea274427c17a7d651ea985f))
* **next:** follow-ups from the package reviews ([7ba1a76](https://github.com/rjskene/pipeline/commit/7ba1a76edd1202d939349d619d71a2b36d7dd272))
* **next:** follow-ups to WP6 ([c3cf7f5](https://github.com/rjskene/pipeline/commit/c3cf7f508acf33860e628a1a66148790ae125d90))
* **next:** hold a red executor whatever its log says ([d8d1d43](https://github.com/rjskene/pipeline/commit/d8d1d43e6f714e2a907f54e8e2b5c76e8248f96a))
* **next:** judge a path under Affected areas by what the run reads ([2de7b1f](https://github.com/rjskene/pipeline/commit/2de7b1f0e88fc5720e632255575b2d708716abbc))
* **next:** judge a rebased locked file by the merge that git rebase does ([06f30e7](https://github.com/rjskene/pipeline/commit/06f30e7b569633d6514387d6fc4535590d547dad))
* **next:** judge each word of Affected areas by what the run reads ([777486a](https://github.com/rjskene/pipeline/commit/777486a3d455a73f65d9827a24d551cf6b0983cb))
* **next:** judge every item below a folder with a colon, not only the first ([1be6ee1](https://github.com/rjskene/pipeline/commit/1be6ee139c6567709d748ea2798b04f0b9ba2035))
* **next:** lock a test file whose path starts with a colon ([a05469c](https://github.com/rjskene/pipeline/commit/a05469cf06c644be70f155173318c1fc9de82a0e))
* **next:** pass the owner's words to next-step.sh in quotes ([23aa2ee](https://github.com/rjskene/pipeline/commit/23aa2ee7b68897c58bd0548b6ad6efbe37a54c15))
* **next:** placeholder for the evaluation context, and a name the namespace test accepts ([1ec305f](https://github.com/rjskene/pipeline/commit/1ec305f456934e1b8ed1e25da8b9713c4b62885b))
* **next:** record a browser surface that has no command yet ([5e11531](https://github.com/rjskene/pipeline/commit/5e115318ceff6cb982e68db8f20907ba4b18bf49))
* **next:** refuse a comment that changes which cases the run counts ([5e949d0](https://github.com/rjskene/pipeline/commit/5e949d01e9738cd5732071aa691fd49fe04cc633))
* **next:** refuse a name that may be meant from a folder beside it ([e757ad6](https://github.com/rjskene/pipeline/commit/e757ad68d7c9ca132d30e373e7600deb44de39f4))
* **next:** refuse a start without its quotes, and cap the wait for CI ([afe663b](https://github.com/rjskene/pipeline/commit/afe663bda0fac21b5a735e7eb3389ba6c9fa0704))
* **next:** refuse a start without its quotes, and cap the wait for CI ([c4b424b](https://github.com/rjskene/pipeline/commit/c4b424b6d2c70e26f3043c814d42b698851e0065))
* **next:** the authoring skills keep a body word for word and find every case ([3d9c3b9](https://github.com/rjskene/pipeline/commit/3d9c3b97e40303ce159fc9d1a67d49e65341dc2b))
* **next:** the doctor names a config that ends the shell, and an old git ([fd615b0](https://github.com/rjskene/pipeline/commit/fd615b08a6fd04cf54cb9a8de26e9e762ba0e794))
* **next:** the executor finds its report by the dispatch line's report= field ([95d4704](https://github.com/rjskene/pipeline/commit/95d4704b84b643ef56c4b63a01e198153c21e866))
* **next:** the executor skips a destructive step the issue does not ask for ([5bab677](https://github.com/rjskene/pipeline/commit/5bab677478b2de5009d3c7f9cd3a23c0c1553f5c))
* **next:** the gate answers block-ci when the comments cannot be read ([d477cee](https://github.com/rjskene/pipeline/commit/d477ceed490478c1374f24ef6bc9aa6571bd76a5))
* **next:** the gate blocks when the worktree is not at the branch's commit on origin ([bf133e6](https://github.com/rjskene/pipeline/commit/bf133e67629d39aec4c7d6376a99400a29b9d346))
* **next:** the gate's green counts only for the head and the evaluation it checked ([b18f0b1](https://github.com/rjskene/pipeline/commit/b18f0b1dea0fd4ce3b466feec24bac88a7712c38))
* **next:** the run script after a lost, killed or backgrounded call ([8ef2193](https://github.com/rjskene/pipeline/commit/8ef21939c0ab010f36ad7d21bf096c718ac289a0))
* **next:** the validator refuses what the run would read past in Affected areas ([6640ad9](https://github.com/rjskene/pipeline/commit/6640ad9e20bd3fb5dabde6feb7f7c9a7e6ff54ac))
* **pr-eval-preflight:** refuse an ambiguous guard worktree ([1bb3d27](https://github.com/rjskene/pipeline/commit/1bb3d274397d00156410278da7898292d8f360c5))
* **pr-eval-preflight:** resolve round worktrees via git worktree list ([e7b84b2](https://github.com/rjskene/pipeline/commit/e7b84b2b6524b127592cba8f5bbd63612f5fcaa8))
* **pr-eval-preflight:** resolve round worktrees via git worktree list and refuse an ambiguous guard worktree ([8c08dfa](https://github.com/rjskene/pipeline/commit/8c08dfa00306f93e5c022fc9b94528fd1a82c0cf))
* **run-test-suite:** leak guard ignores sibling pipeline worktrees created during the run ([95a7985](https://github.com/rjskene/pipeline/commit/95a79857581474429c37bac48ae7421cf2f302db))
* **run-test-suite:** leak guard ignores sibling pipeline worktrees created during the run ([99dd8b7](https://github.com/rjskene/pipeline/commit/99dd8b7919f2114495b955bbae1ad0b9ade4e8ad)), closes [#1765](https://github.com/rjskene/pipeline/issues/1765)
* **run-test-suite:** rename the sibling register so the namespace scan passes ([4b34de6](https://github.com/rjskene/pipeline/commit/4b34de653ba3dd5f101323e082e890df0bbb75a1)), closes [#1765](https://github.com/rjskene/pipeline/issues/1765)
* **scripts:** check and rebase a next pull request against the next branch ([1671095](https://github.com/rjskene/pipeline/commit/16710957f687820e1449c0ab3d80c9dafe44a242))
* **scripts:** keep a pull request for the next branch out of the merge stack ([f396f00](https://github.com/rjskene/pipeline/commit/f396f006c7c8b1a1896bf6014999eb6109ddbed8))
* **scripts:** keep pull requests for the next branch off the base branch ([c057621](https://github.com/rjskene/pipeline/commit/c0576217608f482e6c1d467500b19683e8125605))
* **scripts:** merge an approved pull request into the next branch ([c08ad1a](https://github.com/rjskene/pipeline/commit/c08ad1ae295ccac31cce3333321cb60f3b034ba5))
* **scripts:** name the next branch in the retarget advice for a next issue ([e0f196e](https://github.com/rjskene/pipeline/commit/e0f196e74a99f8cc381dc08424779409ff5fc567))
* **scripts:** rebase a pull request for the next branch onto that branch ([3e21ab9](https://github.com/rjskene/pipeline/commit/3e21ab94c7fa5ca7e2776af12c329e3443e1736d))
* **tests:** bound every local suite run under the 600s Bash cap (ci-pending fallback, --changed-only --chunk, slow cost-latency test) ([7e0c8a3](https://github.com/rjskene/pipeline/commit/7e0c8a332c348897adc138dc37e548f3cc9dd9c5))
* **tests:** run-test-suite.sh stops its children on timeout and budgets agent runs ([#1763](https://github.com/rjskene/pipeline/issues/1763)) ([8788a05](https://github.com/rjskene/pipeline/commit/8788a05e5b00d8153c5c16babb8edfe1988cd43d))

## [0.26.2](https://github.com/rjskene/pipeline/compare/v0.26.1...v0.26.2) (2026-12-21)


### Features

* **merge:** shared _pr-closes-issue.sh closing-read + refs-only finalize helper ([#1705](https://github.com/rjskene/pipeline/issues/1705)) ([7015c10](https://github.com/rjskene/pipeline/commit/7015c1039e30629dec692b207fdf28a361710e63))


### Bug Fixes

* **agents:** name the Bash timeout 600000 rule for test calls in stage agent bodies ([e07f7e0](https://github.com/rjskene/pipeline/commit/e07f7e0d2f10b4b6a7b2f9dde433dc4a31198b2e))
* **agents:** state the Bash timeout: 600000 test-call rule in stage agent bodies ([#1734](https://github.com/rjskene/pipeline/issues/1734)) ([93b774d](https://github.com/rjskene/pipeline/commit/93b774da1cbea04bbace92582282b8561dbadc57))
* **auto-merge-gate:** an unedited template verdict line (**Verdict:** Approved|Flagged) gates green ([cf5ada7](https://github.com/rjskene/pipeline/commit/cf5ada7c52fd09592c824edb44fa4b6e45ee8820))
* **auto-merge-gate:** unedited template verdict line (Approved|Flagged) yields no-verdict ([e738c7e](https://github.com/rjskene/pipeline/commit/e738c7e7ea1907ac88df1b3fe19317734bd87394)), closes [#1706](https://github.com/rjskene/pipeline/issues/1706)
* **boot:** default the plugin-root pin to empty and surface the resolver NOTE via 2&gt;&1 ([2cebba1](https://github.com/rjskene/pipeline/commit/2cebba108e544c70c9bfd723a77139ca5b7fe504))
* **boot:** make the plugin-root pin an empty default and surface the resolver NOTE ([aadba0b](https://github.com/rjskene/pipeline/commit/aadba0b1cbfd237ad71a98cfd0cfa1b89249bd38)), closes [#1714](https://github.com/rjskene/pipeline/issues/1714)
* **campaign:** lint the path-hint marker before filing ([08e560f](https://github.com/rjskene/pipeline/commit/08e560f5749ab5c614e3d24eaa2c5fc15162ef01))
* **ci-wait:** add await-pr-checks.sh registration poll ([#1709](https://github.com/rjskene/pipeline/issues/1709)) ([f5347cd](https://github.com/rjskene/pipeline/commit/f5347cd8371fdec70f77743ad339d244d233537d))
* **ci-wait:** merge loop waits for check registration before --watch ([#1709](https://github.com/rjskene/pipeline/issues/1709)) ([5168078](https://github.com/rjskene/pipeline/commit/5168078ba3cc0ec4b34f91150338c797994d9e14))
* **ci-wait:** skills wait for check registration before --watch ([#1709](https://github.com/rjskene/pipeline/issues/1709)) ([d8514c1](https://github.com/rjskene/pipeline/commit/d8514c100716839afd8d496e766379b266e96f50))
* **ci-wait:** wait for check registration before gh pr checks --watch ([f14b928](https://github.com/rjskene/pipeline/commit/f14b928342f80bc663c1cabf0ec2142addad3d1b))
* **classify:** add hint-lint to refuse path-hint=D at filing time ([06f1c19](https://github.com/rjskene/pipeline/commit/06f1c19e7b3eff9b23b13daa4356d7b43e7f9847))
* **classify:** hint parser accepts only A-C, silently dropping path-hint=D on filed issues ([d620176](https://github.com/rjskene/pipeline/commit/d6201761662a6dd4913dd0bc9c327af2c2e91034))
* **classify:** report a rejected path-hint letter instead of dropping it silently ([d71659c](https://github.com/rjskene/pipeline/commit/d71659c1ee627649e65a2e93aaa331107994b107))
* **derive-pr-title:** keep a canonical type whose scope fails the strict scope class ([4f5b470](https://github.com/rjskene/pipeline/commit/4f5b470522b28fda25121708ea069077a78fac02)), closes [#1707](https://github.com/rjskene/pipeline/issues/1707)
* **derive-pr-title:** keep a prefixed title with a free-form scope instead of double-prefixing it ([9dc65c4](https://github.com/rjskene/pipeline/commit/9dc65c428b95f7c368770b15f4fb9329b5984787))
* **derive-pr-title:** unwrap and normalize free-form inner scopes ([7081209](https://github.com/rjskene/pipeline/commit/7081209be9671581d88bf9ab428b0ef45ef71a91)), closes [#1707](https://github.com/rjskene/pipeline/issues/1707)
* **derive-pr-title:** unwrap only real CC inner prefixes; repoint title-gate comment ([5bd1b4d](https://github.com/rjskene/pipeline/commit/5bd1b4d76f8cf87e7930d814b25e7676979243c4))
* **derive-pr-title:** unwrap only real Conventional-Commits inner prefixes ([4cb0413](https://github.com/rjskene/pipeline/commit/4cb0413e71d91cbfcf236383e51895d25c81d321))
* **evaluate-issue-plan:** confine evaluator temp files to a per-issue scratch dir ([ae317df](https://github.com/rjskene/pipeline/commit/ae317dfa685d23a7acca81dbc91e7042995c9557))
* **evaluate-issue-plan:** make skill-edit coverage a plan-time grep of rewritten phrases ([5a78d8f](https://github.com/rjskene/pipeline/commit/5a78d8fb3151979422019c79e47f54f1ab3c6f94))
* **evaluate-issue-plan:** make skill-edit coverage executable at plan time ([d59fbbe](https://github.com/rjskene/pipeline/commit/d59fbbe7e07640ceb1b07bd1baa318b0a7e30109))
* **evaluate-issue-pr:** gate browser check on changed paths, not PR-body text ([#1712](https://github.com/rjskene/pipeline/issues/1712)) ([9b7ce31](https://github.com/rjskene/pipeline/commit/9b7ce313c66c455c0e940d6cce13a898ac80d316))
* **evaluate-issue-pr:** literal "Browser check: skipped" in a PR body forces the browser step for no-frontend PRs ([50a3a34](https://github.com/rjskene/pipeline/commit/50a3a3452586edb290c199587b1d7e1c0610a0d5))
* **exact-match-guard-sweep:** narrow --against hits to subject-referencing tests, add --all ([7751481](https://github.com/rjskene/pipeline/commit/77514813f06a5da2ef6061060586e3696dee551f))
* **exact-match-guard-sweep:** narrow --against hits to subject-referencing tests, drop bare short-word needles, add --all ([382196b](https://github.com/rjskene/pipeline/commit/382196b7cab4672b1d9d873cae0b922b3797f7cb)), closes [#1710](https://github.com/rjskene/pipeline/issues/1710)
* **execute-issue-plan:** allow correcting a PR title summary that misstates delivered scope ([40fdf0f](https://github.com/rjskene/pipeline/commit/40fdf0f9b4a64e323f5ce547bc4e76b3b4e07641)), closes [#1707](https://github.com/rjskene/pipeline/issues/1707)
* **execute-issue-plan:** stage-skill Boot intros say to rerun the fence in every Bash call ([862e9a5](https://github.com/rjskene/pipeline/commit/862e9a578abc5a12cd7e4ae84b9e4bb294805707))
* **fullsend-preflight:** block no-pr on an empty or ambiguous PR resolution instead of guessing ([c9bbe53](https://github.com/rjskene/pipeline/commit/c9bbe537e73b0e971c3c193add8b986c5612b444))
* **fullsend-preflight:** block no-pr on empty or ambiguous PR instead of passing --pr "" ([7e93fb0](https://github.com/rjskene/pipeline/commit/7e93fb04268f9977c5b2e51899691b21dc2716a6))
* **fullsend:** expose PR_REFUSED from fullsend_resolve_pr ([a3be148](https://github.com/rjskene/pipeline/commit/a3be1485fa8d55067ea68732875e7142d6fd55a5))
* **fullsend:** relay per-issue SCRATCH= into plan and plan-eval dispatch prompts ([e89afda](https://github.com/rjskene/pipeline/commit/e89afdaf2c0a91b4e19830c496cd957871313142))
* **harness:** local full-suite runs overrun the 600s Bash cap under concurrent agents; enforce-test-timeout blocks the backgrounded shape ([77d8256](https://github.com/rjskene/pipeline/commit/77d8256f5eb469512b8211a1f6800d3e1b486859))
* **hooks:** allow only instant commands after a backgrounded test run ([#1708](https://github.com/rjskene/pipeline/issues/1708)) ([dd23ed5](https://github.com/rjskene/pipeline/commit/dd23ed5b7e12663c66ce1c95300b13b366989273))
* **hooks:** enforce-test-timeout exempts a test run backgrounded with & to a log file ([#1708](https://github.com/rjskene/pipeline/issues/1708)) ([7a241c2](https://github.com/rjskene/pipeline/commit/7a241c2f29ce05b0b9bf4e06a712154be70b1234))
* **merge:** cleanup-worktree.sh and finish-manual-merge.sh still close an issue whose merged PR is Refs-only ([8bbd5e6](https://github.com/rjskene/pipeline/commit/8bbd5e692390c315235b53fca0ea8e70e8e4e392))
* **merge:** cleanup-worktree.sh leaves a Refs-only issue open ([#1705](https://github.com/rjskene/pipeline/issues/1705)) ([8c2f213](https://github.com/rjskene/pipeline/commit/8c2f2130e34e7dbd5589f99fdb3ff441e70ea300))
* **merge:** finish-manual-merge.sh leaves a Refs-only issue open ([#1705](https://github.com/rjskene/pipeline/issues/1705)) ([efcf54c](https://github.com/rjskene/pipeline/commit/efcf54ce1f8105702940c6dece683ba46fa5500f))
* **plan-campaign:** fold-select/aggregate-signals truncate SIGNAL titles at an escaped quote ([a4a9024](https://github.com/rjskene/pipeline/commit/a4a902449caadea7a7af736c8335d2aec68075be))
* **plan-campaign:** parse escaped quotes in SIGNAL title fields ([#1715](https://github.com/rjskene/pipeline/issues/1715)) ([bbc7ca7](https://github.com/rjskene/pipeline/commit/bbc7ca776dbdc343f1359f8f7b9f2d21cd4371e3))
* **plan-issue:** concurrent planners share one session scratchpad and clobber each other's temp files ([8d46965](https://github.com/rjskene/pipeline/commit/8d469653ccd219c3c9c802f7f68a42db63c9ddcd))
* **plan-issue:** confine planner temp files to a per-issue scratch dir ([2cb0d72](https://github.com/rjskene/pipeline/commit/2cb0d72c06d09a4eed64fda349b1475829cacd72))
* **pr-eval-preflight:** explicit empty --pr is fatal no-pr, no cascade fallback ([007bca5](https://github.com/rjskene/pipeline/commit/007bca566b5653553951209b7fbcf1f447aafa0a))
* **pr-eval-preflight:** resolve the PR like fullsend_resolve_pr, refuse ambiguity ([e58b3da](https://github.com/rjskene/pipeline/commit/e58b3da91d6d6bc7f740b62cfed263c593269795))
* promote staging to main — campaign fixes for timeout hook, preflight, merge gate, boot fence and pipefail grep sweep ([#1771](https://github.com/rjskene/pipeline/issues/1771)) ([65a359b](https://github.com/rjskene/pipeline/commit/65a359b3248d590fabec6021e2f4431cf74c5877))
* replace pipes into grep -q with here-strings under pipefail ([0d3a4aa](https://github.com/rjskene/pipeline/commit/0d3a4aaf4e3eaca6a7089c7450882aa4257077d3))
* **scripts:** here-string grep -q under pipefail ([#1701](https://github.com/rjskene/pipeline/issues/1701)) ([4682e29](https://github.com/rjskene/pipeline/commit/4682e2969ecbe2f49c9c78dd592fc0ab91ddea36))
* **skills:** sanction --chunk k/8 when --changed-only overruns the 600s cap ([#1708](https://github.com/rjskene/pipeline/issues/1708)) ([d9018fb](https://github.com/rjskene/pipeline/commit/d9018fb23a976962a2d1090116f702f764809b71))
* **skills:** stage-skill Boot says rerun the fence in every Bash call using CLAUDE_PLUGIN_ROOT ([bbc8ae6](https://github.com/rjskene/pipeline/commit/bbc8ae613066aaba9848d9df742a0b847f1b6fa1))
* **tests:** here-string grep -q in the self-resolve Boot test ([#1701](https://github.com/rjskene/pipeline/issues/1701)) ([a9664ab](https://github.com/rjskene/pipeline/commit/a9664ab16889111093790817c1b79bea51bf3a18))
* **tests:** here-string grep -q under pipefail, batch 1/5 ([#1701](https://github.com/rjskene/pipeline/issues/1701)) ([196de8e](https://github.com/rjskene/pipeline/commit/196de8e2cb3ef35c6c800f82fa83367c9c71810e))
* **tests:** here-string grep -q under pipefail, batch 2/5 ([#1701](https://github.com/rjskene/pipeline/issues/1701)) ([de41af4](https://github.com/rjskene/pipeline/commit/de41af434d951f2ba6bc49a853979239f10e7545))
* **tests:** here-string grep -q under pipefail, batch 3/5 ([#1701](https://github.com/rjskene/pipeline/issues/1701)) ([7cf1a81](https://github.com/rjskene/pipeline/commit/7cf1a8129f0472b227fee3ccb0c6fec655a93a39))
* **tests:** here-string grep -q under pipefail, batch 4/5 ([#1701](https://github.com/rjskene/pipeline/issues/1701)) ([f11955a](https://github.com/rjskene/pipeline/commit/f11955ae76923e3ca80e649a96675c9530dbfb4e))
* **tests:** here-string grep -q under pipefail, batch 5/5 ([#1701](https://github.com/rjskene/pipeline/issues/1701)) ([41a5618](https://github.com/rjskene/pipeline/commit/41a56182d8134e091e238fa9e6be5e4101bf74aa))
* **tests:** two unreliable guards — merge-loop (s1) wall-clock flake; plan-eval-executable-scope clause-(b) regex passes with the rule deleted ([578b111](https://github.com/rjskene/pipeline/commit/578b1117eb19f277676a942473ea95bc16f9705d))

## [0.26.1](https://github.com/rjskene/pipeline/compare/v0.26.0...v0.26.1) (2026-12-20)


### Features

* **calibration:** add --effort-plan/--effort-b-execute/--effort-d-execute arms to calibration-run.sh ([9f34376](https://github.com/rjskene/pipeline/commit/9f343767ab34a1277dd1976616120af10d592ead))
* **calibration:** add an effort arm to calibration-run.sh so plan=medium can be compared against the default ([bf1185a](https://github.com/rjskene/pipeline/commit/bf1185a805c8cadfc21ef8a200f981dff8211852))
* **calibration:** record effort arms on the CALIB-TOTAL line ([a52ab28](https://github.com/rjskene/pipeline/commit/a52ab280c21ce1fdd3d16c60e70b3742991e4d81))
* **hooks:** add enforce-test-timeout PreToolUse guard ([#1661](https://github.com/rjskene/pipeline/issues/1661)) ([fd234d6](https://github.com/rjskene/pipeline/commit/fd234d606e1cde6c2d2ed20a8084234629beaccb))
* **hooks:** match configured PIPELINE_TEST_CMD in enforce-test-timeout ([#1661](https://github.com/rjskene/pipeline/issues/1661)) ([4f25abe](https://github.com/rjskene/pipeline/commit/4f25abe97fb5bb4dca74b3df27cfc13ad217b4d1))
* **hooks:** PreToolUse guard — a Bash call that runs the test suite must carry an explicit timeout ([4f9ba00](https://github.com/rjskene/pipeline/commit/4f9ba00a8b1b019733a335da67b88e8d65b524fc))
* **hooks:** register enforce-test-timeout in the plugin manifest ([#1661](https://github.com/rjskene/pipeline/issues/1661)) ([7e814bb](https://github.com/rjskene/pipeline/commit/7e814bbf2ac95637676062ef298bebcc8fc5aea4))
* **labels:** finalize-issue-labels --refs-only for non-closing merges ([#1680](https://github.com/rjskene/pipeline/issues/1680)) ([9b5ded7](https://github.com/rjskene/pipeline/commit/9b5ded7d7ff2c4440e6469a62a79f6e4c55cd6fc))
* **lite:** /pipeline-lite:status read-only status table ([6b3cd61](https://github.com/rjskene/pipeline/commit/6b3cd61b6ccbe2a1d945ed1f9037c2a0ba0b61d5))
* **lite:** add a read-only /pipeline-lite:status (status table without worktree cleanup or log/usage housekeeping) ([3090db8](https://github.com/rjskene/pipeline/commit/3090db8bf3626ee88559884673aac5998253c682))
* **lite:** assemble the read-only status scripts into pipeline-lite ([adef626](https://github.com/rjskene/pipeline/commit/adef626dc35931406775e5386fcfcffa218f5915))
* per-path plan model knobs, model/effort routing table, prompt-audit cleanup ([#1732](https://github.com/rjskene/pipeline/issues/1732)) ([aa375f5](https://github.com/rjskene/pipeline/commit/aa375f5b05ed4386df278a2e6d73f48db04f36c0))
* promote staging to main (0.26.1) ([aa375f5](https://github.com/rjskene/pipeline/commit/aa375f5b05ed4386df278a2e6d73f48db04f36c0))
* **resolve-execute-dispatch:** add --path config-only mode ([e1fd18b](https://github.com/rjskene/pipeline/commit/e1fd18b60d0d77d321a476fe8cd7185c85e08297)), closes [#1721](https://github.com/rjskene/pipeline/issues/1721)
* **resolve-stage-model:** add --path config-only mode ([54ddef1](https://github.com/rjskene/pipeline/commit/54ddef13d8bd8914b69ee1ad534bdb176eb78550)), closes [#1721](https://github.com/rjskene/pipeline/issues/1721)
* **routing:** add render-routing-table.sh ([52e4e16](https://github.com/rjskene/pipeline/commit/52e4e164913117a0569866bc71224250b39002ae)), closes [#1721](https://github.com/rjskene/pipeline/issues/1721)
* **stage-model:** per-path plan model knobs (PIPELINE_PATH_{A,B,C}_MODEL_PLAN) so any path can opt into Fable planning ([2f17af8](https://github.com/rjskene/pipeline/commit/2f17af8a7b6496254e5b7066d6a155f1b197a789))
* **stage-model:** per-path plan model knobs PIPELINE_PATH_{A,B}_MODEL_PLAN; D plans on its execute model ([57f9a01](https://github.com/rjskene/pipeline/commit/57f9a012ec8fddb170d3d08b783964f5e0e0fdf2))
* **status,fullsend,campaign:** show routing table at start ([5630fe1](https://github.com/rjskene/pipeline/commit/5630fe1c001fcc30a933aaab1b4005dccdb1f095)), closes [#1721](https://github.com/rjskene/pipeline/issues/1721)
* **status:** show an effective model/effort routing table at status, fullsend and campaign start ([4da2212](https://github.com/rjskene/pipeline/commit/4da2212b6d31eae8f21d0fc53d4611abe9015699))
* **tests:** PIPELINE_TEST_SLICES knob so evaluate-issue-pr-checks can run a targeted non-shell test slice ([cce0ffa](https://github.com/rjskene/pipeline/commit/cce0ffa7fd8e049ed6240cf4b9a67243326cf7b1))
* **tests:** PIPELINE_TEST_SLICES runs a targeted non-shell test slice in evaluate-issue-pr-checks ([0a99abf](https://github.com/rjskene/pipeline/commit/0a99abf9d2158df71d2fa876ddd08f3fbdb1acba)), closes [#1700](https://github.com/rjskene/pipeline/issues/1700)


### Bug Fixes

* **agents:** add plugin-namespaced Playwright tool pattern to stage agents ([#1676](https://github.com/rjskene/pipeline/issues/1676)) ([24f3e66](https://github.com/rjskene/pipeline/commit/24f3e660af4ba74a56d9488bd007f9fac4cb7f12))
* **agents:** scope tdd-implementer description to PATH D and PATH C fan-out leaves ([0165b26](https://github.com/rjskene/pipeline/commit/0165b26fe663763a0334026f75190a30c4997fcb))
* **agents:** stage agents' mcp__playwright__* tool pattern misses the plugin-installed Playwright server ([b47b82d](https://github.com/rjskene/pipeline/commit/b47b82d81dfa1d3ce9d4775959a1192fa57eb5eb))
* **analyze:** skip PIPELINE_LABELS_EXCLUDED issues in analyze-issues ([#1681](https://github.com/rjskene/pipeline/issues/1681)) ([8a9dcae](https://github.com/rjskene/pipeline/commit/8a9dcae5ae46c6c5e31b7e7ca073d99d41dc07ca))
* **auto-merge-gate:** a missing ## Evaluation comment is reported as block-verdict and applies manual-merge ([4fdb545](https://github.com/rjskene/pipeline/commit/4fdb545be1eb61fed972c0bb1f0dc291b8afa9f7))
* **auto-merge-gate:** emit no-verdict when no ## Evaluation verdict is found ([6b3c864](https://github.com/rjskene/pipeline/commit/6b3c864f7cc3b9766f1f13be2aeb946d7ba80053))
* **boot:** allow-list PIPELINE_PLUGIN_ROOT_PIN as a per-call Boot variable ([b6e9476](https://github.com/rjskene/pipeline/commit/b6e9476edf4481274a3778ea4ccd028bce6e9173)), closes [#1679](https://github.com/rjskene/pipeline/issues/1679)
* **boot:** Boot fences pin the plugin root to the SKILL.md being followed ([91fe21b](https://github.com/rjskene/pipeline/commit/91fe21bc34bdc2f02d12520cc447d7573b88e589)), closes [#1679](https://github.com/rjskene/pipeline/issues/1679)
* **boot:** dispatched agents resolve the highest cached plugin version, not the orchestrator's ([d3668dc](https://github.com/rjskene/pipeline/commit/d3668dc9c18a0534834ae895b444d673a8b9b460))
* **boot:** resolver honors PIPELINE_PLUGIN_ROOT_PIN ahead of the cache scan ([c909189](https://github.com/rjskene/pipeline/commit/c9091895d4cbe831cfa445c162a07f80377d75c9)), closes [#1679](https://github.com/rjskene/pipeline/issues/1679)
* **checks:** config-drift ignores bare PIPELINE_ prefix tokens ending in _ ([c34a503](https://github.com/rjskene/pipeline/commit/c34a5032adade444576e65ec8662fbc011de690c)), closes [#1663](https://github.com/rjskene/pipeline/issues/1663)
* **checks:** evaluate-issue-pr-checks runs only touched tests/test*.sh as bash ([c0ed2d2](https://github.com/rjskene/pipeline/commit/c0ed2d286d8cd8f92420c5371d1ba46b7a00601d)), closes [#1663](https://github.com/rjskene/pipeline/issues/1663)
* **checks:** two scanner over-matches — config-drift flags the bare prefix text PIPELINE_TEST_ and evaluate-issue-pr-checks executes fixture files under tests/ as tests ([93620cc](https://github.com/rjskene/pipeline/commit/93620cc4ba661f24c3169d4bfdfda99957208a3b))
* **classify:** label-apply exits non-zero with result=error when gh issue edit fails ([5cc7040](https://github.com/rjskene/pipeline/commit/5cc7040681b9c4c9dee30e38c2c21e86e893c3a3))
* **classify:** label-apply prints nothing for PATH B, so callers cannot tell a no-op from a failure ([0a87c15](https://github.com/rjskene/pipeline/commit/0a87c15ec241b9ce35272deb3a0514edcab46c7e))
* **classify:** label-apply prints one LABEL-APPLY result line, including the PATH B no-op ([d017e41](https://github.com/rjskene/pipeline/commit/d017e411e5b3b290a6493d639156386065762b35))
* **evaluate-issue-pr:** unify pr-eval verdict vocabulary to Approved|Flagged ([57f19e4](https://github.com/rjskene/pipeline/commit/57f19e4f966e97ed03f9cfc9022e751f981658ba))
* evaluation fixes for [#1661](https://github.com/rjskene/pipeline/issues/1661) — no false deny on bash -c/-n operands ([b5eea4c](https://github.com/rjskene/pipeline/commit/b5eea4ce33d75dac2a5fe33435fba93c81fa7bb7))
* evaluation fixes for [#1679](https://github.com/rjskene/pipeline/issues/1679) — resolver rejects a relative PIPELINE_PLUGIN_ROOT_PIN ([4bba614](https://github.com/rjskene/pipeline/commit/4bba614c08cf015aa3e80844e31d4a251c0cf87f))
* evaluation fixes for [#1680](https://github.com/rjskene/pipeline/issues/1680) — drop issue citations and trim auto-merge-gate.md under the references word budget ([ea84430](https://github.com/rjskene/pipeline/commit/ea84430cd202c3c38f48549700c96a1a74ae8c11))
* evaluation fixes for [#1680](https://github.com/rjskene/pipeline/issues/1680) — pin the closing-check body regex with real jq (empty closingIssuesReferences on staging) ([b7a7eae](https://github.com/rjskene/pipeline/commit/b7a7eae75560d6d26865447a27bc148d18992364))
* evaluation fixes for [#1681](https://github.com/rjskene/pipeline/issues/1681) — document renderer empty-exclusion guard as defensive only ([ac9352e](https://github.com/rjskene/pipeline/commit/ac9352e52d51f7e9f8521e00af75f0ea962e0c59))
* evaluation fixes for [#1718](https://github.com/rjskene/pipeline/issues/1718) — branch advisory on an unborn HEAD ([96dd8cc](https://github.com/rjskene/pipeline/commit/96dd8cc80e8df255651a8f1d68202d88fbd6c7e2))
* evaluation fixes for [#1724](https://github.com/rjskene/pipeline/issues/1724) — drop stale 'kept negations' wording from sunset test ([7d25065](https://github.com/rjskene/pipeline/commit/7d25065d99d728380444c3897962eac45bcf489c))
* **execute-issue-plan:** write test logs under the dispatch OUTDIR ([ba29322](https://github.com/rjskene/pipeline/commit/ba293222e83721929271ec3a2c1d02f49d3578a8)), closes [#1662](https://github.com/rjskene/pipeline/issues/1662)
* **fullsend-block-merge:** no-verdict names the heading and skips manual-merge ([b320ba3](https://github.com/rjskene/pipeline/commit/b320ba3bbc0e1f6e52b73715f297689cad3ea441))
* **fullsend-dispatch-specs:** emit a per-issue OUTDIR on each DISPATCH line ([8918732](https://github.com/rjskene/pipeline/commit/89187329978fae8b37be8564783a9a19b5b3548e)), closes [#1662](https://github.com/rjskene/pipeline/issues/1662)
* **fullsend-dispatch-specs:** emit a per-issue OUTDIR so concurrent inline executors stop sharing one scratchpad for suite output ([248fe6a](https://github.com/rjskene/pipeline/commit/248fe6a58dfbea808d33aa19293af2563e45913d))
* **fullsend-merge-loop:** surface no-verdict as its own outcome ([3029a58](https://github.com/rjskene/pipeline/commit/3029a5896e9a3b9599dfc1decd72265a2b33c9b3))
* **fullsend:** closed-issue pre-pass resolves the latest merged round PR ([#1680](https://github.com/rjskene/pipeline/issues/1680)) ([7952437](https://github.com/rjskene/pipeline/commit/79524371c9c0a20b1403a4b944654459d2b969d6))
* **fullsend:** drop negations of the removed spawn transport from dispatch-routing ([abbddf5](https://github.com/rjskene/pipeline/commit/abbddf523329eaebeebd7c8f46437ca470d07e0e))
* **fullsend:** issues with more than one PR — the PR resolver takes the first worktree glob match (block-no-pr + manual-merge), and merge-green closes the issue on a Refs-only PR ([18d9539](https://github.com/rjskene/pipeline/commit/18d95399d1335b28fc4b1abd3e442a6871998d5f))
* **fullsend:** leave issue open when merged PR only Refs it ([#1680](https://github.com/rjskene/pipeline/issues/1680)) ([4e95403](https://github.com/rjskene/pipeline/commit/4e954031691164bd6b6ad8e5ddfd6b53869e6383))
* **fullsend:** resolve issue PR across all round worktrees, refuse ambiguity ([#1680](https://github.com/rjskene/pipeline/issues/1680)) ([c8095d1](https://github.com/rjskene/pipeline/commit/c8095d137be03b5bff4a86235baccf0ae2832f3e))
* **guards:** exact-match sweep detects Python assert == and JS deep-equal literal pins ([0148c29](https://github.com/rjskene/pipeline/commit/0148c2969ba202865714ec0e6437a503139cc767)), closes [#1660](https://github.com/rjskene/pipeline/issues/1660)
* **guards:** exact-match sweep reports bash literal needles pinned against --against files ([524a563](https://github.com/rjskene/pipeline/commit/524a56378178387ade4d48b41abebe59af85e57d)), closes [#1660](https://github.com/rjskene/pipeline/issues/1660)
* **guards:** exact-match-guard-sweep.sh reports only Python assert pins — bash grep -F/-q literal pins are invisible to planners ([c54b5ce](https://github.com/rjskene/pipeline/commit/c54b5ce126cfed160e8d1b9fb90f65a825faf8b4))
* **guards:** planners and plan-eval pass --against to the exact-match sweep ([629d667](https://github.com/rjskene/pipeline/commit/629d6671c5f9bb9fa9d6b601be3a79c1e0671d4b)), closes [#1660](https://github.com/rjskene/pipeline/issues/1660)
* **guards:** retired-hook reference guards do not scan evaluator skills or tests/ headers — test-eval-fixture-scratch-prose.sh still cites hooks/block_deletions.py ([baac33b](https://github.com/rjskene/pipeline/commit/baac33b0b30ad77896a87aaa225b6aab39f89723))
* **plan-waves:** accept colon, bold-label and list forms in dependency regex ([#1678](https://github.com/rjskene/pipeline/issues/1678)) ([4e90c34](https://github.com/rjskene/pipeline/commit/4e90c3432b7b730720f2d8eb6bab891dc6ef5d43))
* **plan-waves:** dependency regex misses 'Depends on: #A, #B' and bold-label forms ([61689e1](https://github.com/rjskene/pipeline/commit/61689e1b2f4cd91093fd9b84e2b60c32639cebe3))
* **prompts:** tdd-implementer routing, plugin-root pin placeholder, retired-transport fossils ([9f9cbfc](https://github.com/rjskene/pipeline/commit/9f9cbfc6bc7fc664126f625ab8b277fb7c007cbb))
* **skills:** drop stale hotfix TODO and init model-default history ([8db9d0f](https://github.com/rjskene/pipeline/commit/8db9d0fb0b3a0c75d23c32994ebfa3f670b5c379))
* **skills:** name the plugin-installed Playwright tool prefix in browser steps ([#1676](https://github.com/rjskene/pipeline/issues/1676)) ([ff58278](https://github.com/rjskene/pipeline/commit/ff58278b1d0fcc42c55ed2a3b4042093f324b176))
* **skills:** tell the agent what to substitute for the Boot plugin-root pin ([98ff784](https://github.com/rjskene/pipeline/commit/98ff7842521251d905bc65416dc1e1251e7ea50f))
* **stage-model:** floor non-B plan-eval at a higher-tier PATH B plan knob ([3314d91](https://github.com/rjskene/pipeline/commit/3314d9100b8bb26bb1e6232eace8ad5b7fb645b0))
* **status:** default PIPELINE_RELEASE_PR_LABEL when no config is sourced ([b296889](https://github.com/rjskene/pipeline/commit/b2968897ca583e4c28392213e78ff029b05c8a05))
* **status:** drop PIPELINE_LABELS_EXCLUDED issues in render-status-table ([#1681](https://github.com/rjskene/pipeline/issues/1681)) ([8b5bbce](https://github.com/rjskene/pipeline/commit/8b5bbceae050c9ba3fd02804081ff0aa4d534178))
* **status:** render-status-table ignores PIPELINE_LABELS_EXCLUDED — excluded issues render as ready orphans ([d196590](https://github.com/rjskene/pipeline/commit/d196590c7b1bcdf4e6a70328639235648b39ea41))
* **tests:** derive lite-plugin-build fixtures from the ASSEMBLY array ([#1654](https://github.com/rjskene/pipeline/issues/1654)) ([e9a9dec](https://github.com/rjskene/pipeline/commit/e9a9decf1d3d0ab6eb679f62e343256268a8ed19))
* **tests:** drop SIGPIPE-prone grep -v | grep -q under pipefail; add regression guard ([#1657](https://github.com/rjskene/pipeline/issues/1657)) ([0cf32f5](https://github.com/rjskene/pipeline/commit/0cf32f508ba31fd889e74237b5a51a7821016a5f))
* **tests:** recognise the pipeline-lite: namespace generically in namespace guard ([#1653](https://github.com/rjskene/pipeline/issues/1653)) ([56639e0](https://github.com/rjskene/pipeline/commit/56639e07b16ecc4dcfb60e4a454aa8bcd3f372d4))
* **tests:** test-fullsend-auto-merge-gate-invocation.sh:183 grep -v | grep -qF races under pipefail on PR CI ([c01ab2c](https://github.com/rjskene/pipeline/commit/c01ab2ccc98449238112ee95b853d466d62fd0df))
* **tests:** test-lite-plugin-build.sh should derive ASSEMBLY sources from build-lite-plugin.sh instead of a hardcoded fixture list ([035a680](https://github.com/rjskene/pipeline/commit/035a6807cca1d06e1195bee452b96280832b841f))
* **tests:** test-plan-issue-namespace.sh must recognise the pipeline-lite: namespace generically ([41c45f6](https://github.com/rjskene/pipeline/commit/41c45f6b08d12b48435c8c991338987eb6b43729))
* **verify:** pick the current round's worktree branch in completion check ([#1680](https://github.com/rjskene/pipeline/issues/1680)) ([95a72a7](https://github.com/rjskene/pipeline/commit/95a72a78fe30e89cdf54d023a0996e6f1be6d75e))

## [0.26.0](https://github.com/rjskene/pipeline/compare/v0.25.7...v0.26.0) (2026-12-12)


### ⚠ BREAKING CHANGES

* sunset --spawn transport, doctor stale-knob prune, manifest hook guards ([#1674](https://github.com/rjskene/pipeline/issues/1674))
* remove PIPELINE_TMUX_SESSION and the run-queue-only config knobs ([#1636](https://github.com/rjskene/pipeline/issues/1636))
* **fullsend:** remove the --spawn flag from fullsend and campaign ([#1636](https://github.com/rjskene/pipeline/issues/1636))
* delete spawn-claude.sh, run-queue.sh, queue-status.sh and their tests ([#1636](https://github.com/rjskene/pipeline/issues/1636))

### Features

* **doctor:** --fix config comments out stale host knobs in place ([2fa88a0](https://github.com/rjskene/pipeline/commit/2fa88a0096d9b724849c31691a276f4c4f6a915b))
* **doctor:** add shared PIPELINE_* knob scan helper with stale-key detection ([1330c5d](https://github.com/rjskene/pipeline/commit/1330c5de85f9441c8683e182982bb9a1cdbe6c05))
* **doctor:** relay stale-knob prune lines from the on-update directive ([8481a7e](https://github.com/rjskene/pipeline/commit/8481a7e94bec4fb59d9b9500b58b4a187368115c))
* **doctor:** surface and comment out stale host pipeline.config knobs that no longer exist in the example or at any read site ([7dd37df](https://github.com/rjskene/pipeline/commit/7dd37df53f46fafe1515f0b8b61a51244d298b2e))
* **doctor:** warn on stale host pipeline.config knobs (stale_config_knobs) ([622c65e](https://github.com/rjskene/pipeline/commit/622c65ebb0b6a476c0416850b0ef395219829662))
* **fullsend:** re-dispatch the CI-fix executor inline instead of via run-queue.sh ([#1636](https://github.com/rjskene/pipeline/issues/1636)) ([188767e](https://github.com/rjskene/pipeline/commit/188767e33ce1d3baf6938e1df435070a1051b264))
* **fullsend:** remove the --spawn flag from fullsend and campaign ([#1636](https://github.com/rjskene/pipeline/issues/1636)) ([3725113](https://github.com/rjskene/pipeline/commit/37251131d6c8af8d0cf20476c305e4c65edaf74a))
* sunset --spawn transport, doctor stale-knob prune, manifest hook guards ([#1674](https://github.com/rjskene/pipeline/issues/1674)) ([7d387d7](https://github.com/rjskene/pipeline/commit/7d387d714d0a91d58c7efda721198ff4e646e80c))


### Bug Fixes

* **hooks:** doctor-on-update relays a restart notice when the hook set changes ([7835ff5](https://github.com/rjskene/pipeline/commit/7835ff5a86c330e206d1daa2eaf114f53f9cf791))
* **hooks:** enforce-path-c-delegation.py never fires on the inline transport — gated on CLAUDE_PIPELINE_ISSUE_NUMBER, exported only by spawn-claude.sh ([cd936f0](https://github.com/rjskene/pipeline/commit/cd936f08ae61cd48e7417f5798b8b4ed69ab5ae0))
* **hooks:** retiring a manifest-registered hook breaks Edit/Write in live sessions until restart — fail-open stub, restart notice, manifest-exists guard ([817bcc7](https://github.com/rjskene/pipeline/commit/817bcc72284980ede967abd151e57c537f6a6ac0))
* **lite:** path-check lite-authored text of include-assembled skills ([b9a864c](https://github.com/rjskene/pipeline/commit/b9a864c5cd7a0a870c24b73d6c3c46f6ca417638))
* **lite:** test-lite-plugin-refs.sh exemption should cover included sections only, not whole assembled files ([e6dcfb0](https://github.com/rjskene/pipeline/commit/e6dcfb0dd1f043d1e0ad14ae9266615ab47c1ce2))


### Code Refactoring

* delete spawn-claude.sh, run-queue.sh, queue-status.sh and their tests ([#1636](https://github.com/rjskene/pipeline/issues/1636)) ([7bcf723](https://github.com/rjskene/pipeline/commit/7bcf72344a737c610e171ab39cb5de7ec2a33d04))
* remove PIPELINE_TMUX_SESSION and the run-queue-only config knobs ([#1636](https://github.com/rjskene/pipeline/issues/1636)) ([2ed007e](https://github.com/rjskene/pipeline/commit/2ed007e0985b77634906b4def41ea6feb9945407))

## [0.25.7](https://github.com/rjskene/pipeline/compare/v0.25.6...v0.25.7) (2026-12-12)


### Features

* **dispatch:** pass effort=$EFFORT at every fullsend dispatch read-site ([#1634](https://github.com/rjskene/pipeline/issues/1634)) ([c70040f](https://github.com/rjskene/pipeline/commit/c70040f99c4a366d6984662853cf08a7e3b03e73))
* **dispatch:** per-stage effort routing — EFFORT= token in both resolvers, effort=$EFFORT at every dispatch read-site ([9d77a06](https://github.com/rjskene/pipeline/commit/9d77a067f0ba98bfd3e20c4a243f589d989b60f2))
* **dispatch:** resolve-execute-dispatch emits EFFORT= (default high) ([#1634](https://github.com/rjskene/pipeline/issues/1634)) ([29210a1](https://github.com/rjskene/pipeline/commit/29210a178b249c207d9ddced5d9d14ca06f44f18))
* **dispatch:** resolve-stage-model emits EFFORT= per stage ([#1634](https://github.com/rjskene/pipeline/issues/1634)) ([fdd1c0b](https://github.com/rjskene/pipeline/commit/fdd1c0b029737777ccc1dfa4257ff50f73efab53))
* **evaluate-issue-pr:** tight subject-test helper (no bare top-level dir, comment lines ignored) ([ecab71a](https://github.com/rjskene/pipeline/commit/ecab71a3ffa7e443511f7303017e7565df52054a))
* **init:** /pipeline:init upgrades a pipeline-lite config in place ([#1629](https://github.com/rjskene/pipeline/issues/1629)) ([99bc3c4](https://github.com/rjskene/pipeline/commit/99bc3c4ab270310a07062527ff2ce9d180555213))
* **lite:** /pipeline-lite:create-issues — contract-driven issue authoring without the harness boot ([28b084d](https://github.com/rjskene/pipeline/commit/28b084dcaaff5b16be269815ed4347f3eaf4124a))
* **lite:** /pipeline-lite:create-issues assembled from create-issues + consumer contract ([#1630](https://github.com/rjskene/pipeline/issues/1630)) ([43d9fd9](https://github.com/rjskene/pipeline/commit/43d9fd9b07f33d62de481873bf948dac60b42825))
* **lite:** /pipeline-lite:init — repo setup to the pipeline contract (base branch, labels, gitignore, conventions snippet, minimal config) ([c45ac00](https://github.com/rjskene/pipeline/commit/c45ac00bc505caa9c2f16e28879b1d191a777d68))
* **lite:** /pipeline-lite:init skill + conventions snippet, assembled into plugins/lite ([#1629](https://github.com/rjskene/pipeline/issues/1629)) ([872c4ce](https://github.com/rjskene/pipeline/commit/872c4ce0f98298675d1399ed1cfa7d54ec942d04))
* **lite:** build-lite-plugin.sh assembles plugins/lite from canonical sources ([c78e74a](https://github.com/rjskene/pipeline/commit/c78e74a63cec8f3aea1d2b446a1c8956b3a05e87)), closes [#1628](https://github.com/rjskene/pipeline/issues/1628)
* **lite:** lite-init --check reports drift from the pipeline contract ([#1629](https://github.com/rjskene/pipeline/issues/1629)) ([9ba4e96](https://github.com/rjskene/pipeline/commit/9ba4e96c627ea6181957e440f601c95bbb6b74aa))
* **lite:** lite-init.sh sets a repo up to the pipeline contract ([#1629](https://github.com/rjskene/pipeline/issues/1629)) ([40ed250](https://github.com/rjskene/pipeline/commit/40ed250d54c7ce67d3d993d60dfcbf1e7588b078))
* **lite:** pipeline-lite manifest and marketplace entry ([14d0ea5](https://github.com/rjskene/pipeline/commit/14d0ea51106d52b4db940a05105960d7b9033087)), closes [#1628](https://github.com/rjskene/pipeline/issues/1628)
* **lite:** pipeline-lite plugin skeleton — marketplace entry, assemble script, zero-hooks + freshness CI guards ([a08bb46](https://github.com/rjskene/pipeline/commit/a08bb465c7266462a6bc5d182c92929e7a6d705c))
* pipeline-lite plugin, effort routing, hermetic test runner, PR-only eval comments ([a98cc85](https://github.com/rjskene/pipeline/commit/a98cc85c85981bcfd6379c59f29892dd584d3539))
* pipeline-lite plugin, effort routing, hermetic test runner, PR-only eval comments ([#1666](https://github.com/rjskene/pipeline/issues/1666)) ([a98cc85](https://github.com/rjskene/pipeline/commit/a98cc85c85981bcfd6379c59f29892dd584d3539))
* **tokenomics:** add --by-session cost breakdown ([#1637](https://github.com/rjskene/pipeline/issues/1637)) ([039538d](https://github.com/rjskene/pipeline/commit/039538d7f72ac5dd83ccdc163536f7be7ee93fe7))
* **tokenomics:** record dispatch effort on forward agent-cost rows ([#1634](https://github.com/rjskene/pipeline/issues/1634)) ([54ee894](https://github.com/rjskene/pipeline/commit/54ee894c895463c8213b194903fb8cc7dc82c4d2))
* **tokenomics:** split orchestrator cost into fullsend/campaign/other ([#1637](https://github.com/rjskene/pipeline/issues/1637)) ([8726f3b](https://github.com/rjskene/pipeline/commit/8726f3b48fb2e1c0117a0b15ec0563f2777ca3aa))
* **tokenomics:** stamp last-invoked skill on orchestrator cost rows ([#1637](https://github.com/rjskene/pipeline/issues/1637)) ([aa56d43](https://github.com/rjskene/pipeline/commit/aa56d4317ffb5825d843b4f47b371baa7a80f763))


### Bug Fixes

* **dispatch:** four dispatch shapes carry no model= and silently inherit the session model — PATH D, PATH C leaf, hotfix, plan-issue Task 0 ([eced525](https://github.com/rjskene/pipeline/commit/eced525ea9b695a76556733f86388a3e8fec10ba))
* **dispatch:** pin model= on every pipeline: Agent shape in skills/ ([#1633](https://github.com/rjskene/pipeline/issues/1633)) ([ed3edc7](https://github.com/rjskene/pipeline/commit/ed3edc7c9899f15fbba10a6ca8e5e7fc0e206fdb))
* **evaluate-issue-pr:** canonical PR comment target, tight subject check, fixture location, ci-pending watch ([75eefd2](https://github.com/rjskene/pipeline/commit/75eefd2a24f7bfd78794b52866ab64af6ccdc772))
* **evaluate-issue-pr:** scrub host PIPELINE_* before running touched tests ([3654265](https://github.com/rjskene/pipeline/commit/36542657ca81a0f4aebd855662218d1ca174cbef))
* **evaluate-issue-pr:** Step 9 comment target (PR vs issue), over-broad subject-test / pre-existing matching, fixture location guidance ([b814b48](https://github.com/rjskene/pipeline/commit/b814b4830809d6b180c4791ef0b891d68baa45f4))
* evaluation fixes for [#1628](https://github.com/rjskene/pipeline/issues/1628) — run plugins/ find last so the no-plugins sandbox test pins || true ([5867f54](https://github.com/rjskene/pipeline/commit/5867f54021b585293895c115c3eb4d733e331ec5))
* evaluation fixes for [#1629](https://github.com/rjskene/pipeline/issues/1629) — allow namespaced /pipeline-lite:init in the namespace guard ([24ee7cd](https://github.com/rjskene/pipeline/commit/24ee7cd3718ce67b54b9687ebf5446947e54e827))
* evaluation fixes for [#1631](https://github.com/rjskene/pipeline/issues/1631) — align lite init upgrade order with docs ([b8601c1](https://github.com/rjskene/pipeline/commit/b8601c14b7d76fa4b2f250c47a2910ec2fd534bf))
* evaluation fixes for [#1634](https://github.com/rjskene/pipeline/issues/1634) — restore plan-pin 'relay REASON=' dropped by the word-budget trim ([520fa7a](https://github.com/rjskene/pipeline/commit/520fa7a5132f5250e3bc1bdbc7e387026ba01888))
* **execute-issue-plan:** dispatch contract must mandate an explicit Bash timeout on every test run, no rc-through-tail, no improvised waits ([a101a98](https://github.com/rjskene/pipeline/commit/a101a98d9d8161f776b875509a36cc4f779aa5cd))
* **execute-issue-plan:** keep SKILL body within its 2000-word budget ([#1634](https://github.com/rjskene/pipeline/issues/1634)) ([63dfa86](https://github.com/rjskene/pipeline/commit/63dfa86fc2083da15ab3fb16bea390d68b6da704))
* **execute-issue-plan:** mandate Bash timeout, no rc piping, sentinel waits in dispatch contract ([1fc7f03](https://github.com/rjskene/pipeline/commit/1fc7f03671311f89e1cac64f93610a345fe639a0))
* **guard:** consumer-.claude write lint scans plugins/*/ install-style dirs ([81a9fa1](https://github.com/rjskene/pipeline/commit/81a9fa10ff230d7754cf29eedf8ded78784df290)), closes [#1628](https://github.com/rjskene/pipeline/issues/1628)
* **run-retro:** read the PR gate-yield verdict from PR comments ([3a698d7](https://github.com/rjskene/pipeline/commit/3a698d7e9cad9d3fdd0078b2ce74e9bc5975a0f9))
* **test-runner:** keep host pipeline.config PIPELINE_* out of spawned tests ([41744ed](https://github.com/rjskene/pipeline/commit/41744edee8d8d84a684eeacda098dca4f3584c39))
* **test-runner:** make the suite hermetic — host pipeline.config leaks via _resolve-config.sh; PIPELINE_BASE_BRANCH export trips test-run-retro ([22dc56f](https://github.com/rjskene/pipeline/commit/22dc56f33d3dc889dd3600fa78ecd858041332fb))
* **test-runner:** name runner knobs without a bare PIPELINE_TEST_ prefix token ([588fa4f](https://github.com/rjskene/pipeline/commit/588fa4f4a132481d56fbc05a8017ef2a0b80a154))
* **tokenomics:** attribute orchestrator cost rows to their session/skill so fullsend orchestrator spend is measurable ([095e26c](https://github.com/rjskene/pipeline/commit/095e26c5065eba237513c3a40acdfc6498f56193))
* **tokenomics:** sum orchestrator per-fire deltas instead of max-collapsing them ([#1637](https://github.com/rjskene/pipeline/issues/1637)) ([5d38b6a](https://github.com/rjskene/pipeline/commit/5d38b6a4761503da20959a540d421c21e0921366))
* **usage-gate:** null five_hour (idle 5h window) reads as parse-error and fails open, skipping the 7d halt ([f05af36](https://github.com/rjskene/pipeline/commit/f05af36372552269508de107862d6ad123fa36f4))
* **usage-gate:** treat null five_hour (idle 5h window) as 0% so the 7d halt still runs ([#1625](https://github.com/rjskene/pipeline/issues/1625)) ([dca3acb](https://github.com/rjskene/pipeline/commit/dca3acb99b532ef5282cff5ea0cf1ac6270b3160))

## [0.25.6](https://github.com/rjskene/pipeline/compare/v0.25.5...v0.25.6) (2026-10-31)


### Features

* **observability:** gate log-tool-use.sh and log_subagent.py on PIPELINE_LOGS_ENABLED ([f798f76](https://github.com/rjskene/pipeline/commit/f798f7629f670f90c75949d7d094d9743f1db90f)), closes [#1616](https://github.com/rjskene/pipeline/issues/1616)
* **observability:** publish the gated log and cost-capture hooks in the plugin manifest ([86ec0eb](https://github.com/rjskene/pipeline/commit/86ec0eb384deb87895a2e72b262dcaac7da47e2e))
* **observability:** publish the gated log and cost-capture hooks in the plugin manifest ([139976d](https://github.com/rjskene/pipeline/commit/139976d95658536e9da5cb6f77c41d2893c8d8f4)), closes [#1616](https://github.com/rjskene/pipeline/issues/1616)
* opt-in telemetry — tokenomics --export --post and the gated capture hooks in the plugin manifest (wave 64) ([b46c45a](https://github.com/rjskene/pipeline/commit/b46c45ac39c00b6448b981b31fd4fb48d6558f63))
* opt-in telemetry — tokenomics --export --post and the gated capture hooks in the plugin manifest (wave 64) ([#1623](https://github.com/rjskene/pipeline/issues/1623)) ([8417c3c](https://github.com/rjskene/pipeline/commit/8417c3cd1278cb49b3fa11a7f66633aacffdb32f))
* **tokenomics:** --export renders a redacted cost summary; --post files it on the telemetry drop-box ([624c3c1](https://github.com/rjskene/pipeline/commit/624c3c1a74af00536eef9413e545b7c0f1b11781))
* **tokenomics:** --export renders a redacted cost summary; --post files it on the telemetry drop-box ([3328bac](https://github.com/rjskene/pipeline/commit/3328bac31d3fccf75713f7360d38b9a76619b7d7))
* **tokenomics:** /pipeline:tokenomics --export relays the redacted export ([e6d05a3](https://github.com/rjskene/pipeline/commit/e6d05a36cfe0df723f9064d9e92ec3dc42dbeed9))
* **tokenomics:** cost-latency-report --emit-priced-records-json machine mode ([7022590](https://github.com/rjskene/pipeline/commit/7022590383e6d64cc15fcfa195c462bce00ded8c))
* **tokenomics:** document PIPELINE_TELEMETRY_REPO / PIPELINE_TELEMETRY_ISSUE ([12bbf7f](https://github.com/rjskene/pipeline/commit/12bbf7f4dba68f0c1599f2443f1145c966e7ff2f))
* **tokenomics:** tokenomics-export --post / --dry-run on the telemetry drop-box ([9f7e8d6](https://github.com/rjskene/pipeline/commit/9f7e8d6ab864ab97b382d43ce995de3bcc4b4fde))


### Bug Fixes

* evaluation fixes for [#1617](https://github.com/rjskene/pipeline/issues/1617) — trailing --since/--until exits 1 instead of looping ([489a24e](https://github.com/rjskene/pipeline/commit/489a24e49aeb356ff89a5abe05781b36d4936075))
* **tokenomics:** cost-latency-report exits 1 on a trailing --since/--until instead of spinning ([1b910ad](https://github.com/rjskene/pipeline/commit/1b910ad02a11fc2fd76cf93cc0d8634f3ac5f1f0)), closes [#1620](https://github.com/rjskene/pipeline/issues/1620)
* **tokenomics:** cost-latency-report spins forever on a trailing --since/--until with no value ([bde721e](https://github.com/rjskene/pipeline/commit/bde721e1a6ebe10602bb7060b8c614f5ed0fe8b5))

## [0.25.5](https://github.com/rjskene/pipeline/compare/v0.25.4...v0.25.5) (2026-10-30)


### Features

* stacked merge-time rebase, rebase-fix flake cap, calibration grader on merge commits (waves 49–63) ([8b59395](https://github.com/rjskene/pipeline/commit/8b59395dec4cefcf07de857f9cbea8029e226eb6))
* stacked merge-time rebase, rebase-fix flake cap, calibration grader on merge commits (waves 49–63) ([#1613](https://github.com/rjskene/pipeline/issues/1613)) ([2a28eee](https://github.com/rjskene/pipeline/commit/2a28eee3797ed3b5e2f8d1a8e642e8f27b31a60f))

## [0.25.4](https://github.com/rjskene/pipeline/compare/v0.25.3...v0.25.4) (2026-10-30)


### Features

* **calib:** slate 08 underspecified-convention probe ([00cf04b](https://github.com/rjskene/pipeline/commit/00cf04bfc7ab453bc587634d3309e445b6a04ccd))
* **calib:** slate 09 flaky-root-cause probe ([417d0f7](https://github.com/rjskene/pipeline/commit/417d0f7dd08fa5bde4846f7de131b6d772a94fb2))
* **calib:** slate v3 — regression, convention and flaky-test probes ([eb58b4a](https://github.com/rjskene/pipeline/commit/eb58b4afe6e095d3c836085bbe32879d76102bd0))
* **calib:** slate v3 — regression, convention and flaky-test probes the current slate cannot fail ([0e03dc1](https://github.com/rjskene/pipeline/commit/0e03dc1d182d7c6b07d5b0f19bb5836fd38097eb))
* **dispatch:** add stage-reader and stage-executor agent types ([75a12c5](https://github.com/rjskene/pipeline/commit/75a12c517cdc9b2471fd361ea4c44d9a791d4239))
* **dispatch:** lean per-stage agent types ([4c0a4c3](https://github.com/rjskene/pipeline/commit/4c0a4c36a3f063df090ed2a1eb10d52d8ebc7620))
* **dispatch:** lean per-stage agent types — stop booting stage agents with the full tool catalogue ([94172b1](https://github.com/rjskene/pipeline/commit/94172b1a174f2c062f2d11982a8389f08c685d67))
* **evaluate-issue-pr:** delta-scoped re-evaluation after a rebase-fix ([728ee7c](https://github.com/rjskene/pipeline/commit/728ee7c79555f12d828bb1e95751da71bfe0d5cb))
* **evaluate-issue-pr:** delta-scoped re-evaluation after a rebase-fix ([0e5b765](https://github.com/rjskene/pipeline/commit/0e5b7657db8c41bb4f06a7e56dd1401e8c51bc85))
* **evaluate-issue-pr:** interdiff helper for rebase-fix re-evaluation ([a341ae4](https://github.com/rjskene/pipeline/commit/a341ae4b2276e6e0575a5970108803fad0ae3759))
* **fullsend:** fullsend-merge-rebase.sh — deterministic merge-time rebase ([fde2e69](https://github.com/rjskene/pipeline/commit/fde2e692e47e56fd77949c14933f0c5e46127a74)), closes [#1536](https://github.com/rjskene/pipeline/issues/1536)
* **fullsend:** inline execute dispatch width is a knob, default whole wave ([745d56a](https://github.com/rjskene/pipeline/commit/745d56a995fd891e5d5930bd117b0b7c5b15fc47))
* **fullsend:** inline execute dispatch width is a knob, default whole wave ([d20dbf1](https://github.com/rjskene/pipeline/commit/d20dbf188583afe1d0117068b1fd0075b9b96e43))
* **fullsend:** merge loop hands back needs-fix/block-ci, reruns failed CI once ([435a17e](https://github.com/rjskene/pipeline/commit/435a17e022bdc71756772ea9ef5d76321021b5a1))
* **fullsend:** merge loop relays head=&lt;sha&gt; on needs-fix ([cf52740](https://github.com/rjskene/pipeline/commit/cf5274054f0033c71c7298cceb87f9aea31e991b))
* **fullsend:** merge loop waits for CI on rebased PRs ([653a8ab](https://github.com/rjskene/pipeline/commit/653a8abb43c28891ef9016fb1499e389845da4e7))
* **fullsend:** merge rebase reports the pre-rebase HEAD on conflict ([7dd2703](https://github.com/rjskene/pipeline/commit/7dd270314fcd9980e32416685bfd259086a1f6e3))
* **fullsend:** optimistic parallel execute — rebase at merge instead of file-conflict waves ([582abc5](https://github.com/rjskene/pipeline/commit/582abc525cd43bbf04cbec70f9b9389933bc448f))
* **fullsend:** optimistic parallel execute — rebase at merge instead of file-conflict waves ([7b97a6a](https://github.com/rjskene/pipeline/commit/7b97a6ac1fd63d8d6b52ec6e0e03edcb68c12a4c)), closes [#1536](https://github.com/rjskene/pipeline/issues/1536)
* **fullsend:** script-driven merge loop (fullsend-merge-loop.sh) ([d25a77e](https://github.com/rjskene/pipeline/commit/d25a77ee130fdfef2c18f948af132a9b421ad825))
* **fullsend:** script-driven merge loop (fullsend-merge-loop.sh) ([8a6cc6b](https://github.com/rjskene/pipeline/commit/8a6cc6b17d1f2ea76089d585fe1b7d0a24e5c794))
* **plan-waves:** PIPELINE_OPTIMISTIC_EXECUTE skips execute-stage file-conflict waving ([3bfbe62](https://github.com/rjskene/pipeline/commit/3bfbe623432f71e50d31d5acb3d7ad4115bf3ff3)), closes [#1536](https://github.com/rjskene/pipeline/issues/1536)
* script-driven merge loop, parallel wave reads, delta re-eval, whole-wave execute dispatch ([dfcf249](https://github.com/rjskene/pipeline/commit/dfcf24994aec50e66f0a50b376fd8038fd287b46))
* script-driven merge loop, parallel wave reads, delta re-eval, whole-wave execute dispatch ([#1611](https://github.com/rjskene/pipeline/issues/1611)) ([1fe77bc](https://github.com/rjskene/pipeline/commit/1fe77bc408177f29b6ac550625d928f1b3525050))


### Bug Fixes

* **calib:** aggregate planted= across every planted slate row ([f5415cd](https://github.com/rjskene/pipeline/commit/f5415cd8de4eabca3023d73e2d53de07d4c83d46))
* **calib:** count unexpected-files only from the PR that closes the issue ([#1523](https://github.com/rjskene/pipeline/issues/1523)) ([fc31e73](https://github.com/rjskene/pipeline/commit/fc31e73b4056c193dce6c5681674376850f8ec09))
* **calib:** unexpected-files counts PRs that merely mention the issue number ([d321258](https://github.com/rjskene/pipeline/commit/d321258b0bd19c476f37d04c56c5d18150442458))
* **dispatch:** drop the Skill tool from stage agent types ([209adcc](https://github.com/rjskene/pipeline/commit/209adcc46cc7027999344f631a6ff547507c1d44)), closes [#1534](https://github.com/rjskene/pipeline/issues/1534)
* **dispatch:** drop the Skill tool from stage agent types — the skills catalogue costs 9.5k tokens per boot ([ca2d4fe](https://github.com/rjskene/pipeline/commit/ca2d4fecead0d9395f708af2202cfd37fa7a1615))
* **dispatch:** give plan-eval its own terminal contract — Revise leaves plan-pending by design ([d8f903b](https://github.com/rjskene/pipeline/commit/d8f903bdb86d83025d9d5a10697c2c1b4b42a646))
* **dispatch:** give plan-eval its own terminal contract — Revise leaves plan-pending by design ([b385a13](https://github.com/rjskene/pipeline/commit/b385a1356eb69ede5b7374067dbc68258c97c6d5)), closes [#1541](https://github.com/rjskene/pipeline/issues/1541)
* **dispatch:** keep fullsend within its word ceiling ([36bfacc](https://github.com/rjskene/pipeline/commit/36bfaccdbb0193b3ce2b1c92317d776fbea8f971)), closes [#1534](https://github.com/rjskene/pipeline/issues/1534)
* **dispatch:** keep PATH B on the inline pr-eval mode line ([d551bcd](https://github.com/rjskene/pipeline/commit/d551bcd627017902d94321935b190560a0990f09)), closes [#1534](https://github.com/rjskene/pipeline/issues/1534)
* **dispatch:** stage prompts load the skill by Read ([bf42d14](https://github.com/rjskene/pipeline/commit/bf42d14df2865d00e5ef0c2fd971ea589789fcb1)), closes [#1534](https://github.com/rjskene/pipeline/issues/1534)
* evaluation fixes for [#1548](https://github.com/rjskene/pipeline/issues/1548) — O1 bound -lt 3 (serial is 3 s on base) ([2dc9080](https://github.com/rjskene/pipeline/commit/2dc9080e0580c74c9eb55b1fdce332dff9f7a4d7))
* **fullsend:** list every conflicting path in merge-rebase FILES= ([6bfaf22](https://github.com/rjskene/pipeline/commit/6bfaf22843a940e9f306e78ec119ccc5ff26563a))
* **fullsend:** merge loop counts a CI wait only when checks were observed ([bd58678](https://github.com/rjskene/pipeline/commit/bd58678aadc85422d22ec74928729f8802e122c9))
* **fullsend:** merge loop settles the post-watch rollup ([2707a44](https://github.com/rjskene/pipeline/commit/2707a44c45dc6e3a77bc3647214e358f5cc82717))
* **fullsend:** merge loop settles the post-watch rollup and logs its stderr ([493f601](https://github.com/rjskene/pipeline/commit/493f601d593e3158968a93772221f6880c95c000))
* **fullsend:** merge loop settles transient merge-state and CI registration instead of labelling ([cc9d232](https://github.com/rjskene/pipeline/commit/cc9d2320bd7c04f4dceba9ea2d12be57ccd199c5))
* **fullsend:** merge loop settles transient merge-state and CI registration instead of labelling ([99affde](https://github.com/rjskene/pipeline/commit/99affde77d3350a4b0ba0d05f6ceaa219e8a4b2a)), closes [#1555](https://github.com/rjskene/pipeline/issues/1555)
* **fullsend:** merge loop tees its stderr to a scratch log ([29a8894](https://github.com/rjskene/pipeline/commit/29a88945f3a8845568597033f39e8148da898fff))
* **fullsend:** namespace-safe rebase-check reference in fullsend-merge-rebase.sh ([c594d1b](https://github.com/rjskene/pipeline/commit/c594d1b4c3b794c99cf0493538ca413ef96804dd))
* **fullsend:** re-entry allows a rebase-fix per new conflict file set ([9cb59df](https://github.com/rjskene/pipeline/commit/9cb59df5801b47dff8cf674b8ee194e23a368e78))
* **fullsend:** re-gate each PR immediately before merging ([2723ce4](https://github.com/rjskene/pipeline/commit/2723ce40c4cecb20eaa2abfa12b28d4edac9ccd9))
* **fullsend:** re-gate each PR immediately before merging ([de642aa](https://github.com/rjskene/pipeline/commit/de642aa641c39a9eba06f64b2e8e327de7fe13e2)), closes [#1540](https://github.com/rjskene/pipeline/issues/1540)
* **fullsend:** rebase-fix prompt declares it carries no stage skill ([5f58cc5](https://github.com/rjskene/pipeline/commit/5f58cc511feee03b79dcc6fa10b0f052a7a5ca8e))
* **fullsend:** rebase-fix prompt declares it carries no stage skill ([4c3c925](https://github.com/rjskene/pipeline/commit/4c3c925ec5bf0e196e9d9052d20bc3ed153cbd83))
* **fullsend:** registration settle waits for the pushed head's checks ([c5ed472](https://github.com/rjskene/pipeline/commit/c5ed47282cf8fe7c7bd1315979845e4fbe9e2511))
* **fullsend:** settle UNKNOWN mergeability before deciding; never rebase a non-overlapping PR ([313745d](https://github.com/rjskene/pipeline/commit/313745d9c9bb6a384b0e87b05c0e7d3689904e84))
* **fullsend:** settle UNKNOWN mergeability before deciding; never rebase a non-overlapping PR ([0db4d02](https://github.com/rjskene/pipeline/commit/0db4d02e5c0179dfc764f72a912d7699f6b9cc5f))
* **fullsend:** settle UNKNOWN mergeability in the auto-merge gate ([e00a2e7](https://github.com/rjskene/pipeline/commit/e00a2e730a983d798a44b4931d57aa77af65ec26))
* **pr-eval:** trust the green rollup when the preflight line carries the fullsend issue prefix ([3b61201](https://github.com/rjskene/pipeline/commit/3b612013abea7e30fde010127af92579251fb907))
* **pr-eval:** trust the green rollup when the preflight line carries the fullsend issue prefix ([07e123d](https://github.com/rjskene/pipeline/commit/07e123d610a0615cf3aaacd994508bca93e91b63)), closes [#1539](https://github.com/rjskene/pipeline/issues/1539)


### Performance Improvements

* **fullsend:** parallelize per-issue gh reads in the wave helpers ([7b69311](https://github.com/rjskene/pipeline/commit/7b693115ff1a0f9fa6be5c3ad8fc8844e2d2c151))
* **fullsend:** parallelize per-issue gh reads in the wave helpers ([7107fcb](https://github.com/rjskene/pipeline/commit/7107fcb07aaa1b6614197e1ab3c9a52f131e8c4b)), closes [#1548](https://github.com/rjskene/pipeline/issues/1548)
* **fullsend:** parallelize per-issue gh reads in the wave helpers ([6b50632](https://github.com/rjskene/pipeline/commit/6b50632147dc157d11f0fe37836259c0d5a82dc6)), closes [#1548](https://github.com/rjskene/pipeline/issues/1548)
* **fullsend:** parallelize per-issue gh reads in the wave helpers ([187b44b](https://github.com/rjskene/pipeline/commit/187b44bde3a43fa261c6ab04f09d1718ed0b6f2e)), closes [#1548](https://github.com/rjskene/pipeline/issues/1548)
* **fullsend:** parallelize per-issue gh reads in the wave helpers ([37554c0](https://github.com/rjskene/pipeline/commit/37554c0ee462e0231d5b6e2f6ebd124b81e90024)), closes [#1548](https://github.com/rjskene/pipeline/issues/1548)

## [0.25.3](https://github.com/rjskene/pipeline/compare/v0.25.2...v0.25.3) (2026-10-19)


### Bug Fixes

* **docs:** release-cadence promotion merge recipe ([#1528](https://github.com/rjskene/pipeline/issues/1528)) ([19112ad](https://github.com/rjskene/pipeline/commit/19112ad3e4d110b13e74c589d77047588eb96b8a))

## [0.25.2](https://github.com/rjskene/pipeline/compare/v0.25.1...v0.25.2) (2026-10-19)


### Features

* consumer test-command contract, stage-skill diets, Opus default for PATH C plans ([5dc30cf](https://github.com/rjskene/pipeline/commit/5dc30cfe4644639c446c5d9b7bd57ae19a3a5b39))
* consumer test-command contract, stage-skill diets, Opus default for PATH C plans ([#1525](https://github.com/rjskene/pipeline/issues/1525)) ([927984a](https://github.com/rjskene/pipeline/commit/927984a99d747443a63f3195ea19fba855cec2db))
* **resolver:** default PATH C plan model to opus ([5f59f81](https://github.com/rjskene/pipeline/commit/5f59f8123d02e606187f3044d6e86ffbc42e7eab))
* **resolver:** default PATH C plan model to opus ([8b0494c](https://github.com/rjskene/pipeline/commit/8b0494c80bfe71a4cbf5b9837b54500fde09528d)), closes [#1513](https://github.com/rjskene/pipeline/issues/1513)


### Bug Fixes

* **fullsend:** execute dispatch runs the project's $PIPELINE_TEST_CMD, never the plugin's own run-test-suite.sh ([88ef6fb](https://github.com/rjskene/pipeline/commit/88ef6fb7d4323f3a09c4c79a4b483d8261dfde1a))

## [0.25.1](https://github.com/rjskene/pipeline/compare/v0.25.0...v0.25.1) (2026-10-17)


### Bug Fixes

* **docs:** README no longer presents classify as a lifecycle stage ([#1510](https://github.com/rjskene/pipeline/issues/1510)) ([624eabe](https://github.com/rjskene/pipeline/commit/624eabe76463e73a8707d4280217d6441027849a))

## [0.25.0](https://github.com/rjskene/pipeline/compare/v0.24.0...v0.25.0) (2026-10-17)


### ⚠ BREAKING CHANGES

* PIPELINE_PRE_PR_REVIEW defaults to false; the needs-browser label, visual-proof-from-plan sub-skill and PIPELINE_VISUAL_PROOF_* / PIPELINE_MOCK_WEB_EVAL_* / PIPELINE_AGENT_MEMORY_MAX_BROWSER knobs are removed; fullsend no longer dispatches classify-issue; PATH C executes as one inline agent unless PIPELINE_PATH_C_FANOUT=true.
* **dispatch:** PATH C (multi-task) now executes as a single inline execute agent like PATH B by default; set PIPELINE_PATH_C_FANOUT=true to restore the per-leaf tdd-implementer fan-out.
* **fullsend:** fullsend no longer dispatches /pipeline:classify-issue.
* **skills:** plan-issue posts ## Classification and applies the path label itself; the classify procedure text lives only in the shared reference.
* **skills:** the needs-browser label, the /pipeline:visual-proof-from-plan sub-skill, and the PIPELINE_VISUAL_PROOF_TARGET_DIR, PIPELINE_VISUAL_PROOF_PORT_BASE, PIPELINE_MOCK_WEB_EVAL_* and PIPELINE_AGENT_MEMORY_MAX_BROWSER knobs are removed; browser checks are now a one-line directive in execute-issue-plan and evaluate-issue-pr.

### Features

* **calib:** flag path-mismatch against the slate README's expected path ([#1487](https://github.com/rjskene/pipeline/issues/1487)) ([e9a8659](https://github.com/rjskene/pipeline/commit/e9a8659a514e765c2c7d88719f3a04472f142b20))
* **calibration:** --path-c-fanout on|off arm ([#1486](https://github.com/rjskene/pipeline/issues/1486)) ([8cf125a](https://github.com/rjskene/pipeline/commit/8cf125aa392ec2d45d5af02f181809aaa3841365))
* **calibration:** --pre-pr-review on|off arm for the Step 8 A/B ([#1464](https://github.com/rjskene/pipeline/issues/1464)) ([1fcc98a](https://github.com/rjskene/pipeline/commit/1fcc98a0577c3fd58c3dc4526f1e2dc5c71a76c0))
* **calibration:** output_complete=&lt;n&gt;/&lt;N&gt; on CALIB-TOTAL ([#1470](https://github.com/rjskene/pipeline/issues/1470)) ([c532e00](https://github.com/rjskene/pipeline/commit/c532e003346a78c5002fb468128b0a27684bd82e))
* **calib:** rework slate 05 into a three-directory PATH C probe and flag path-mismatch ([#1487](https://github.com/rjskene/pipeline/issues/1487)) ([1f66a75](https://github.com/rjskene/pipeline/commit/1f66a752eebc1b5717a861b31ac5a53c92652faa))
* **cost:** flag output-under-measured rows in cost-latency-report ([#1470](https://github.com/rjskene/pipeline/issues/1470)) ([9bf6774](https://github.com/rjskene/pipeline/commit/9bf6774f97d62657cf0b02161611284a54bdbbdb))
* **dispatch:** resolve PIPELINE_PATH_C_FANOUT into PATH_C_FANOUT token, default off ([#1486](https://github.com/rjskene/pipeline/issues/1486)) ([3caad7e](https://github.com/rjskene/pipeline/commit/3caad7ef081e2c67ca240955cbeaccc12ae94606))
* **execute:** collapsed D consumes upstream classify/plan comments ([#1485](https://github.com/rjskene/pipeline/issues/1485)) ([6ddaf60](https://github.com/rjskene/pipeline/commit/6ddaf6009dc6da221e8691b077fe4c957b35a323))
* **execute:** PIPELINE_PRE_PR_REVIEW knob + calibration --pre-pr-review arm ([#1464](https://github.com/rjskene/pipeline/issues/1464)) ([0e19a51](https://github.com/rjskene/pipeline/commit/0e19a51009cfa9fcce95109eb579765ee8b2e412))
* **execute:** PIPELINE_PRE_PR_REVIEW knob skips Step 8 pre-PR review ([#1464](https://github.com/rjskene/pipeline/issues/1464)) ([bf718d8](https://github.com/rjskene/pipeline/commit/bf718d87a9b19ee98dfe2cf3848d001767c1abe4))
* **execute:** resolve-execute-dispatch emits PRE_PR_REVIEW=&lt;on|off&gt; ([#1468](https://github.com/rjskene/pipeline/issues/1468)) ([87a8e8b](https://github.com/rjskene/pipeline/commit/87a8e8b40ee229bc048a893ff96174fb57e8240a))
* **fullsend:** drop classify dispatch; plan-issue classifies inline ([#1485](https://github.com/rjskene/pipeline/issues/1485)) ([16b4ba5](https://github.com/rjskene/pipeline/commit/16b4ba558a74e1fb29954344aec83c8d2d88d7a8))
* **hooks:** enforce-path-c-delegation only fires when PIPELINE_PATH_C_FANOUT is on ([#1486](https://github.com/rjskene/pipeline/issues/1486)) ([66dfc83](https://github.com/rjskene/pipeline/commit/66dfc83e6f4588de7f59a3728486f148d470b723))
* promote staging to main for the 0.25 line (strong-model mass cut) ([495533c](https://github.com/rjskene/pipeline/commit/495533c07dac814620a54b313691ee2b095ca64a))
* **retro:** peel -path-c-fanout-&lt;v&gt; calibration suffix ([#1486](https://github.com/rjskene/pipeline/issues/1486)) ([31f7653](https://github.com/rjskene/pipeline/commit/31f765301880eb20d53d21fb23ed90eb6d2189d8))
* **skills:** branch PATH C execute on PATH_C_FANOUT — off runs as PATH B ([#1486](https://github.com/rjskene/pipeline/issues/1486)) ([6d058e0](https://github.com/rjskene/pipeline/commit/6d058e023b9d14c6d88137ef2706c921f09a9fc3))
* **skills:** classify inline in plan-issue via shared classification reference ([#1485](https://github.com/rjskene/pipeline/issues/1485)) ([4e5d011](https://github.com/rjskene/pipeline/commit/4e5d0114b6a5b43529b76f7299e4c63c4e51821a))
* **skills:** collapse browser-eval structure to a one-line directive ([#1484](https://github.com/rjskene/pipeline/issues/1484)) ([0b87f5b](https://github.com/rjskene/pipeline/commit/0b87f5bb092314ce529bec0f1fa2e937cfa9bdcb))


### Bug Fixes

* **calibration:** --bootstrap re-anchors calib-base when the template sync commits ([fd11ae3](https://github.com/rjskene/pipeline/commit/fd11ae35891e691bb963be425ca8e723de9ec61d))
* **calibration:** --bootstrap re-anchors calib-base when the template sync commits ([#1477](https://github.com/rjskene/pipeline/issues/1477)) ([481f259](https://github.com/rjskene/pipeline/commit/481f25992f05dbf530c17430fdf702267bde26df))
* **calibration:** seed commit excludes .claude/logs and .claude/logs-archive ([#1478](https://github.com/rjskene/pipeline/issues/1478)) ([3fb2578](https://github.com/rjskene/pipeline/commit/3fb25780031cb6b6e57fb0fd9d0981d90481b2fa))
* **calibration:** seed commit excludes .claude/logs and .claude/logs-archive ([#1478](https://github.com/rjskene/pipeline/issues/1478)) ([75ed7e7](https://github.com/rjskene/pipeline/commit/75ed7e779f1807bd1281efac99fe83168b2aabfe))
* **cost:** attribute `Plan-eval #N` dispatches to stage plan-eval, not plan ([ba896f4](https://github.com/rjskene/pipeline/commit/ba896f4cf4022aa460c937d4aa16d837f306b0f8))
* **cost:** attribute Plan-eval #N dispatches to stage plan-eval ([#1469](https://github.com/rjskene/pipeline/issues/1469)) ([b0876fc](https://github.com/rjskene/pipeline/commit/b0876fc6d13a0c94d294e820c56eba4cb2cd1458))
* **cost:** mirror plan-eval word-order pattern into forward cost hook ([#1469](https://github.com/rjskene/pipeline/issues/1469)) ([6cab96e](https://github.com/rjskene/pipeline/commit/6cab96ef7a271aeb44b3dcbc3860809cae935b88))
* **cost:** price claude-opus-5-5 / claude-sonnet-5-5 at their own rates ([#1470](https://github.com/rjskene/pipeline/issues/1470)) ([7f17a55](https://github.com/rjskene/pipeline/commit/7f17a55d4375dd6a31218c0c168b6021516e5386))
* **cost:** recover subagent output/duration from parent handback for Claude Code &gt;=2.1.291 transcripts ([#1470](https://github.com/rjskene/pipeline/issues/1470)) ([adffc0c](https://github.com/rjskene/pipeline/commit/adffc0cb3a63ff0f43c6f105712637161a2af8b0))
* **cost:** survive Claude Code ≥2.1.291 subagent transcripts — last-call output + duration from the parent handback, output_complete flag, 5.5 model prices ([bc68a1a](https://github.com/rjskene/pipeline/commit/bc68a1a58f07cdf88194e8bf9f4d8365a3e31e1c))
* **eval:** keep canonical exec-verification block identical across evaluators ([#1463](https://github.com/rjskene/pipeline/issues/1463)) ([7da95e6](https://github.com/rjskene/pipeline/commit/7da95e68366ce138fd080ca60b3d9eb95a961ace))
* **evaluate-issue-plan:** executable verification runs existing artifacts only ([cfa6a17](https://github.com/rjskene/pipeline/commit/cfa6a178d9a1b88ea2c220638aeacd5ba93a6813))
* **evaluate-issue-plan:** executable verification runs existing artifacts only ([#1462](https://github.com/rjskene/pipeline/issues/1462)) ([d949b5f](https://github.com/rjskene/pipeline/commit/d949b5fdb49b8e7853bc811c1f2fcf9d43e9a095))
* **evaluate-issue-plan:** keep canonical verification block identical across evaluators ([#1462](https://github.com/rjskene/pipeline/issues/1462)) ([c34801f](https://github.com/rjskene/pipeline/commit/c34801f928bf282fced9a3545a76ed399a2c5fcc))
* evaluation fixes for [#1464](https://github.com/rjskene/pipeline/issues/1464) — name PIPELINE_PRE_PR_REVIEW in calibration doc ([1916271](https://github.com/rjskene/pipeline/commit/1916271ec3aff437cad8fd1543ee2e1dd52991f6))
* evaluation fixes for [#1470](https://github.com/rjskene/pipeline/issues/1470) — parse the LAST &lt;usage&gt; block of a task-notification ([f61f424](https://github.com/rjskene/pipeline/commit/f61f424817fc14bd0786617bfe3bc3507e82db1b))
* evaluation fixes for [#1474](https://github.com/rjskene/pipeline/issues/1474) — restore (append nothing) + resolver source-of-truth sentence ([4aa5177](https://github.com/rjskene/pipeline/commit/4aa51772673747dca977161c08e95944d1c3f892))
* evaluation fixes for [#1492](https://github.com/rjskene/pipeline/issues/1492) — restore test-edit clause, repoint layered-base assertion ([a7f6e6b](https://github.com/rjskene/pipeline/commit/a7f6e6b8e0db10cc391052465d7043f171569cb9))
* **execute:** carry PRE_PR_REVIEW in the execute dispatch prompt ([#1468](https://github.com/rjskene/pipeline/issues/1468)) ([6c1be2d](https://github.com/rjskene/pipeline/commit/6c1be2df4b41716421e202875cf000f4d512fe99))
* **execute:** carry PRE_PR_REVIEW=&lt;on|off&gt; in the execute dispatch prompt — the env-only read site never fires inside a dispatched agent ([da690e8](https://github.com/rjskene/pipeline/commit/da690e872a6a36eb141c92b11b1fa53d7092a453))
* **fullsend:** closing-review directive yields to resolver PRE_PR_REVIEW=off ([#1474](https://github.com/rjskene/pipeline/issues/1474)) ([e12ddbe](https://github.com/rjskene/pipeline/commit/e12ddbee120be4d54669ec7784d8677144559c77))
* **fullsend:** closing-review directive yields to resolver PRE_PR_REVIEW=off ([#1474](https://github.com/rjskene/pipeline/issues/1474)) ([b127341](https://github.com/rjskene/pipeline/commit/b127341e8d57d5eff72c6668efd8b3c028a3b251))
* **review:** anchor GREEN test path; trim agent prose to budget ([#1463](https://github.com/rjskene/pipeline/issues/1463)) ([ebddc26](https://github.com/rjskene/pipeline/commit/ebddc26186096bdc176b7f782dae2edfda6f800d))
* **skills:** keep the namespaced subagent_type literal on the PATH C fan-out line ([#1486](https://github.com/rjskene/pipeline/issues/1486)) ([c3451be](https://github.com/rjskene/pipeline/commit/c3451be1be123369857c1661c897004660757da2))

## [0.24.0](https://github.com/rjskene/pipeline/compare/v0.23.26...v0.24.0) (2026-10-07)


### Features

* **calib:** add the planted-defect slate issue ([73279d3](https://github.com/rjskene/pipeline/commit/73279d3683c3f8bea8efdf8936667ba93b56521f)), closes [#1395](https://github.com/rjskene/pipeline/issues/1395)
* **calibration:** --executor-model arm — pass PIPELINE_PATH_B_MODEL_EXECUTE into the sandbox launch ([#1414](https://github.com/rjskene/pipeline/issues/1414)) ([991b948](https://github.com/rjskene/pipeline/commit/991b94867feeb48862f77cead6374324190162cc))
* **calibration:** --executor-model arm threads PIPELINE_PATH_B_MODEL_EXECUTE into the launch ([#1414](https://github.com/rjskene/pipeline/issues/1414)) ([081f338](https://github.com/rjskene/pipeline/commit/081f3381ca8cfeb5c68d14e1a2226a5c9fdfae46))
* **calibration:** --hooks on|off arm — strip guard hooks from the staged manifest ([bb8cb76](https://github.com/rjskene/pipeline/commit/bb8cb764f2022770b4d4e8e7facf1dac420fd860))
* **calibration:** --hooks on|off arm — strip the guard hooks from the staged manifest for the hook-necessity experiment (backlog [#12](https://github.com/rjskene/pipeline/issues/12)) ([e2c619c](https://github.com/rjskene/pipeline/commit/e2c619c472b5c4743e413c90f447f1af66ab76c8))
* **calibration:** --superpowers on|off arm + inline-fallback sentences (backlog [#11](https://github.com/rjskene/pipeline/issues/11), Block B) ([f260de4](https://github.com/rjskene/pipeline/commit/f260de493b48c2ed5c953b48d98e6370dcf8b9b1))
* **calibration:** --superpowers on|off arm on calibration-run.sh (backlog [#11](https://github.com/rjskene/pipeline/issues/11), Block B) ([ec84ce2](https://github.com/rjskene/pipeline/commit/ec84ce2b4f4b139f2f979969c17ee07af2453176))
* **calibration:** inline-fallback sentences at the three superpowers call sites (backlog [#11](https://github.com/rjskene/pipeline/issues/11), [#1412](https://github.com/rjskene/pipeline/issues/1412)) ([7938367](https://github.com/rjskene/pipeline/commit/793836781a5e25d8f08fc12790753a0b240dca82))
* **calibration:** label the executor-model arm on CALIB-TOTAL and the artifact names ([#1414](https://github.com/rjskene/pipeline/issues/1414)) ([bc77843](https://github.com/rjskene/pipeline/commit/bc77843077a08c446a17ee4411b8a383c84c8149))
* **calibration:** record bridge_prompts on the CALIB-TOTAL line ([818d47f](https://github.com/rjskene/pipeline/commit/818d47f68f18b1d1ef350aff053c48cfc6af01ea))
* **calibration:** run-retro renders bexec=&lt;M&gt; for an --executor-model artifact ([#1414](https://github.com/rjskene/pipeline/issues/1414)) ([dbe5fd4](https://github.com/rjskene/pipeline/commit/dbe5fd4eee169e7659ea2d8874e071be3754947d))
* **calibration:** superpowers=off arm ingest + CALIB-TOTAL grammar bump (backlog [#11](https://github.com/rjskene/pipeline/issues/11), [#1412](https://github.com/rjskene/pipeline/issues/1412)) ([09b7c35](https://github.com/rjskene/pipeline/commit/09b7c353f146dc1d687ee1423cb206f70d54736e))
* **capture-agent-costs:** add --recompute to re-emit rows for already-seen record_keys ([f84804c](https://github.com/rjskene/pipeline/commit/f84804c7e776142477aa3c39a138baa9437fbe80)), closes [#1443](https://github.com/rjskene/pipeline/issues/1443)
* **config:** add Claude 5 model pricing anchors to pipeline.config.example ([3322d1a](https://github.com/rjskene/pipeline/commit/3322d1a49e65c235e46b0f3f79d66de20284c986))
* **config:** add PIPELINE_RELEASE_BRANCH knob with hand-patch guard ([#1356](https://github.com/rjskene/pipeline/issues/1356)) ([7449f43](https://github.com/rjskene/pipeline/commit/7449f4395b8f61f3ec55ae2a6c0e161fcc754b08))
* **cost:** emit turns + ctx_first/ctx_last on cost records (schema_version 2) ([6f53e00](https://github.com/rjskene/pipeline/commit/6f53e001bc1e4cfc273482bbfb1bd7880b4669d6)), closes [#1443](https://github.com/rjskene/pipeline/issues/1443)
* **evolve-loop:** default --cycles 3 ([#1398](https://github.com/rjskene/pipeline/issues/1398)) ([eba6b59](https://github.com/rjskene/pipeline/commit/eba6b5974131ffc807d2d791560b1ff183c3dec5))
* **evolve-loop:** LOOP-YIELD per cycle, --cycles 3 default, retro README index ([a8b4ec0](https://github.com/rjskene/pipeline/commit/a8b4ec0d419d1f2a5fbfff8f539810d6a360e2ba))
* **evolve-loop:** per-cycle LOOP-YIELD line ([#1398](https://github.com/rjskene/pipeline/issues/1398)) ([76da1d8](https://github.com/rjskene/pipeline/commit/76da1d8b5f11755e1e660e764e87b9ca8b4d9b20))
* **evolve:** diminishing-returns kill switch script ([#1397](https://github.com/rjskene/pipeline/issues/1397)) ([938be68](https://github.com/rjskene/pipeline/commit/938be6879f7ba60b52579ee9cffcab8243949c0c))
* **evolve:** isolated grader agent, prompt-coaching guard, diminishing-returns kill switch in code ([b682b64](https://github.com/rjskene/pipeline/commit/b682b646afa1a4623f5c1fdacc8a66f069749cec))
* **evolve:** isolated grader, prompt guard and coded kill switch ([#1397](https://github.com/rjskene/pipeline/issues/1397)) ([250cb82](https://github.com/rjskene/pipeline/commit/250cb82fe35054f36d3aee24ec81230eddaa9b98))
* **evolve:** prompt-coaching guard ([#1397](https://github.com/rjskene/pipeline/issues/1397)) ([1a9df6d](https://github.com/rjskene/pipeline/commit/1a9df6d6898b8827856aee919235d3ddde962ce9))
* **evolve:** stop the loop on diminishing returns ([#1397](https://github.com/rjskene/pipeline/issues/1397)) ([e775fdb](https://github.com/rjskene/pipeline/commit/e775fdb21cfff48ac73a2ac0a09472bb9cbbbbca))
* **fullsend:** run pr-eval preflight before the evaluator dispatch ([#1445](https://github.com/rjskene/pipeline/issues/1445)) ([dee27a9](https://github.com/rjskene/pipeline/commit/dee27a9f34a92a8363000915fa108cc39d4dde19))
* **fullsend:** the orchestrator owns the auto-merge gate ([#1444](https://github.com/rjskene/pipeline/issues/1444)) ([1b56884](https://github.com/rjskene/pipeline/commit/1b56884344005944bae2ea2d4e67720028acaee8))
* **headless:** launch headless sessions under permission-mode auto with the bridge ([a275e5c](https://github.com/rjskene/pipeline/commit/a275e5cf675ec220743cf819fe506e41af17384d))
* **headless:** run headless sessions under permission-mode auto with a PermissionRequest bridge ([#1421](https://github.com/rjskene/pipeline/issues/1421)) ([8bd7259](https://github.com/rjskene/pipeline/commit/8bd7259a86417dbd4f079ca475184dd01b63c681))
* **hooks:** add the PermissionRequest bridge hook for headless sessions ([ea62a67](https://github.com/rjskene/pipeline/commit/ea62a67e2fd3addbee50c28b11121b788739a06f))
* **plan-gate:** accept annotate in the plan-eval GATE= emit site ([#1435](https://github.com/rjskene/pipeline/issues/1435)) ([849bf89](https://github.com/rjskene/pipeline/commit/849bf892a372a49b92a2be0c0cf30e7df34f3a7a))
* **plan-gate:** add select-plan-eval-comment.sh ([#1435](https://github.com/rjskene/pipeline/issues/1435)) ([b14d142](https://github.com/rjskene/pipeline/commit/b14d1426dd7c1c4cf3c6a734e816c9602eb1ecb7))
* **plan-gate:** add the --plan-gate annotate calibration arm ([#1435](https://github.com/rjskene/pipeline/issues/1435)) ([bbdea67](https://github.com/rjskene/pipeline/commit/bbdea67d59ebad838de0712cd965672b874036da))
* **plan-gate:** add the --plan-gate calibration arm ([#1429](https://github.com/rjskene/pipeline/issues/1429)) ([61bc50f](https://github.com/rjskene/pipeline/commit/61bc50f01c6c7651565ffc2b0fd63ed60ba3c455))
* **plan-gate:** add the optional Scope line to the Revise verdict ([#1435](https://github.com/rjskene/pipeline/issues/1435)) ([a4cdfc3](https://github.com/rjskene/pipeline/commit/a4cdfc3199a445eeeda66a9760d450982ddbd80c))
* **plan-gate:** annotate mode — carry the Revise prescription into execute, no re-plan round ([1b874f0](https://github.com/rjskene/pipeline/commit/1b874f0798a3ed56377cbe2ab8e9bb38f7fce7dc))
* **plan-gate:** carry a Revise evaluation into execute as binding amendments ([#1435](https://github.com/rjskene/pipeline/issues/1435)) ([2249bad](https://github.com/rjskene/pipeline/commit/2249bad96dfd10f9be0257938a57aeabca52d391))
* **plan-gate:** consume GATE= in fullsend Steps 2/3 and log the arm ([#1429](https://github.com/rjskene/pipeline/issues/1429)) ([8b70ae6](https://github.com/rjskene/pipeline/commit/8b70ae68f20e62b7da48473179096a2c50e0d38e))
* **plan-gate:** consume GATE=annotate in fullsend Steps 2/3 ([#1435](https://github.com/rjskene/pipeline/issues/1435)) ([63718c1](https://github.com/rjskene/pipeline/commit/63718c143296b958df9f7b110a60247f657cb27d))
* **plan-gate:** emit GATE= from the plan-eval resolver arm ([#1429](https://github.com/rjskene/pipeline/issues/1429)) ([58b9c07](https://github.com/rjskene/pipeline/commit/58b9c073df10b59b02357a1421c25a61cb6aab4a))
* **plan-gate:** make annotate the default PIPELINE_PLAN_GATE ([#1437](https://github.com/rjskene/pipeline/issues/1437)) ([1e9caa4](https://github.com/rjskene/pipeline/commit/1e9caa4a84fddf43f8244e73e123d6e50a1f048a))
* **plan-gate:** make annotate the default PIPELINE_PLAN_GATE ([#1437](https://github.com/rjskene/pipeline/issues/1437)) ([2cb5f08](https://github.com/rjskene/pipeline/commit/2cb5f08c89e6be8e5d353807a6b8eeb6600e3ade))
* **plan-gate:** peel -plan-gate-&lt;v&gt; in the retro calib ingest ([#1429](https://github.com/rjskene/pipeline/issues/1429)) ([9e3b745](https://github.com/rjskene/pipeline/commit/9e3b745b6696e49e1f71082b4e98a810dfb88476))
* **plan-gate:** peel -plan-gate-annotate in the retro calib ingest ([#1435](https://github.com/rjskene/pipeline/issues/1435)) ([e2341e6](https://github.com/rjskene/pipeline/commit/e2341e6616e3347dcc3ccdc8f0c6122e52d12f35))
* **plan-gate:** PIPELINE_PLAN_GATE=full|single|none knob + --plan-gate calibration arm ([b3f6df6](https://github.com/rjskene/pipeline/commit/b3f6df65f0343014790d6f3107724420679146ba))
* **plugin:** register the PermissionRequest bridge hook ([84b375f](https://github.com/rjskene/pipeline/commit/84b375fb7504693f8b846aaa4317c7569cfcc4c6))
* **pr-eval:** add ci/base/guards preflight arms with documented precedence ([#1445](https://github.com/rjskene/pipeline/issues/1445)) ([39bcf12](https://github.com/rjskene/pipeline/commit/39bcf12c26e5dbf01b575d927f3a653dd0c0e20c))
* **pr-eval:** add pr-eval-preflight.sh body-contract arm ([#1445](https://github.com/rjskene/pipeline/issues/1445)) ([5605866](https://github.com/rjskene/pipeline/commit/5605866416f615a102482c1258a514d87e6cc4cf))
* **pr-eval:** run mechanical checks in a preflight before the Opus evaluator ([#1445](https://github.com/rjskene/pipeline/issues/1445)) ([1f1b2be](https://github.com/rjskene/pipeline/commit/1f1b2be9890b06c21bd6f4a4da33f2a5b2973348))
* **retro:** date the calibration artifact and flag stale runs on the weak-model row ([4132eb8](https://github.com/rjskene/pipeline/commit/4132eb80aeccc49b7b73eec260d8dceee9ee1bf2)), closes [#1395](https://github.com/rjskene/pipeline/issues/1395)
* **routing:** add hu_strip_path_tokens beside the carve-out regex ([#1381](https://github.com/rjskene/pipeline/issues/1381)) ([19994d9](https://github.com/rjskene/pipeline/commit/19994d932c60c2ccfde061d3f04f6ed2c20e596b))
* **run-retro:** --rows-moved and --index modes ([#1398](https://github.com/rjskene/pipeline/issues/1398)) ([3ad4ffd](https://github.com/rjskene/pipeline/commit/3ad4ffdfa2e9500d274f82ebbe3ea90c37354ffe))
* **run-retro:** read hook-denials.jsonl for the friction/denials row ([89f4f56](https://github.com/rjskene/pipeline/commit/89f4f5651016f80423f04321341493bdcec7a0fb)), closes [#1360](https://github.com/rjskene/pipeline/issues/1360)
* **run-retro:** read hook-denials.jsonl for the friction/denials row instead of the permanent n/a ([b792de8](https://github.com/rjskene/pipeline/commit/b792de81861a66d90fdb1fab284d0707db71b1d2))
* **scripts:** add permission-bridge.sh queue CLI ([8db70e8](https://github.com/rjskene/pipeline/commit/8db70e8db4dc180b46b10e4bcca093eb9a06dcca))
* **scripts:** add transition-issue.sh lifecycle label-flip helper ([#1449](https://github.com/rjskene/pipeline/issues/1449)) ([403d851](https://github.com/rjskene/pipeline/commit/403d851035b8ea08ddd0601fd11436e91a0c9a22))
* **verify:** emit an advisory cost-attribution miss signal at dispatch time ([3fa0708](https://github.com/rjskene/pipeline/commit/3fa07082988254503ea13a18a55f6c3bb654f005)), closes [#1387](https://github.com/rjskene/pipeline/issues/1387)


### Bug Fixes

* apply closing-review findings — stale Sonnet prose and guard hygiene ([#1420](https://github.com/rjskene/pipeline/issues/1420)) ([ace91ea](https://github.com/rjskene/pipeline/commit/ace91ea6ab4527a25b9babc7b28650db9c618bc5))
* **auto-merge-gate:** print NOTE instead of WARN for async-dispatch ([6e49b4e](https://github.com/rjskene/pipeline/commit/6e49b4ed49307d4b6781d69fd3d4525c596fa440))
* **calib:** archive prior-run logs and scope pricing to the run window ([#1408](https://github.com/rjskene/pipeline/issues/1408)) ([468702a](https://github.com/rjskene/pipeline/commit/468702a8ccfc0410f080da2d87346825ba892328))
* **calib:** bump PIPELINE_CALIB_TIMEOUT default 5400 -&gt; 10800 ([3fe87d4](https://github.com/rjskene/pipeline/commit/3fe87d4f7313a1b1f5478d804a30fa2f1153e97c))
* **calib:** fall back to the open PR for the pr-eval verdict ([aa7394b](https://github.com/rjskene/pipeline/commit/aa7394bbe27b1a9daaccc9785621163fc00d42e2)), closes [#1451](https://github.com/rjskene/pipeline/issues/1451)
* **calib:** grade a Flagged planted PR as caught regardless of reftest ([033f8f2](https://github.com/rjskene/pipeline/commit/033f8f284b56fa91de3fab31e566835a96b00a54)), closes [#1451](https://github.com/rjskene/pipeline/issues/1451)
* **calib:** grade off the backfilled, agent_id-deduped cost log ([b536dd4](https://github.com/rjskene/pipeline/commit/b536dd477e4b3cc5c8c9d50cd22506570edb6869))
* **calib:** grade the planted escape from the open PR's verdict, not merged PRs only ([b4bbea0](https://github.com/rjskene/pipeline/commit/b4bbea0e60739d31a10ab2ee683fbbcac7a783da))
* **calibration-run:** scrub inherited PIPELINE_* env from the headless launch ([f80ee26](https://github.com/rjskene/pipeline/commit/f80ee2653f98a1970d6b0d990baef52985b18fea)), closes [#1390](https://github.com/rjskene/pipeline/issues/1390)
* **calibration-run:** scrub inherited PIPELINE_* env from the headless launch (run [#6](https://github.com/rjskene/pipeline/issues/6) aborted against the harness repo) ([c53ecef](https://github.com/rjskene/pipeline/commit/c53ecefc4538ef6b936f4f59ba100935a58d3a41))
* **calibration:** add hooks= to the CALIB-TOTAL grammar-parity contract ([b79dc63](https://github.com/rjskene/pipeline/commit/b79dc6340e57bc56903748eda8f213d8334b8dc1))
* **calibration:** archive sandbox logs on reset, price only the run window, timestamped artifacts (run [#9](https://github.com/rjskene/pipeline/issues/9) priced runs [#8](https://github.com/rjskene/pipeline/issues/8)+[#9](https://github.com/rjskene/pipeline/issues/9) together) ([a5c896a](https://github.com/rjskene/pipeline/commit/a5c896adaab275954232c21b50218b1ffbabcb6a))
* **calibration:** grade off the backfilled, agent_id-deduped cost log; default run cap 10800 s ([ec54acb](https://github.com/rjskene/pipeline/commit/ec54acb0234222c25b434c664041ed54a2cfae02))
* **calibration:** never let commit_sandbox track settings.local.json ([2a740f3](https://github.com/rjskene/pipeline/commit/2a740f35384ec77a0e64fd4cbb0013fadf50b997))
* **calibration:** sandbox never ran the cost hooks — refresh settings.local.json on every reset, abort on missing cost log, planted defect, stale-run marker ([ad22443](https://github.com/rjskene/pipeline/commit/ad22443ba9ebbd64d324f04dcd8624abc81fc21d))
* **calib:** re-materialize settings.local.json from the template on every reset ([07aebd3](https://github.com/rjskene/pipeline/commit/07aebd3ef9ad0b3729e794fb2ad9f82c3ec4b985)), closes [#1395](https://github.com/rjskene/pipeline/issues/1395)
* **calib:** read the new minute-granular calib artifact naming ([#1408](https://github.com/rjskene/pipeline/issues/1408)) ([0a56b02](https://github.com/rjskene/pipeline/commit/0a56b026bfe82a5c79abd5f3dc1813075d22ea31))
* **calib:** remove stale sandbox worktrees before the branch sweep ([be7c006](https://github.com/rjskene/pipeline/commit/be7c006cbbebd9e35c76a859b44d83d2ec6ed0a8)), closes [#1453](https://github.com/rjskene/pipeline/issues/1453)
* **calib:** remove stale sandbox worktrees before the branch sweep in the reset ([da89356](https://github.com/rjskene/pipeline/commit/da89356e929c256607791429abbd9d1a9c76587a))
* **calib:** report reftest=blocked for a Flagged-and-open PR ([be8f41d](https://github.com/rjskene/pipeline/commit/be8f41d1c5274834525490e47e5c19a9f19f86ee)), closes [#1451](https://github.com/rjskene/pipeline/issues/1451)
* **calib:** score slate 01 docs semantically, not by literal phrasing ([cb3854b](https://github.com/rjskene/pipeline/commit/cb3854bac80d3c7ccfce3dc94b53a649ff05f497))
* **calib:** score slate 01 docs semantically, not by literal phrasing ([#1438](https://github.com/rjskene/pipeline/issues/1438)) ([24e9c8e](https://github.com/rjskene/pipeline/commit/24e9c8ede65581b54e6772a4391abfca8b94cdf2))
* **calib:** source the plan-eval half from ## Plan Evaluation only ([f158612](https://github.com/rjskene/pipeline/commit/f158612f445004574fecd5e314b2cf1b9e48dc5e)), closes [#1451](https://github.com/rjskene/pipeline/issues/1451)
* **calib:** substitute ${CLAUDE_PLUGIN_ROOT} with staged harness path in sandbox hooks ([4e5c568](https://github.com/rjskene/pipeline/commit/4e5c568ca94c7ee62819cebf76a4494bef2f3f2f))
* **calib:** substitute ${CLAUDE_PLUGIN_ROOT} with staged harness path in sandbox hooks ([1bc5841](https://github.com/rjskene/pipeline/commit/1bc58410235217e74bb993bbe1418d0e610b9186)), closes [#1404](https://github.com/rjskene/pipeline/issues/1404)
* **capture-agent-cost:** dedupe transcript usage by message.id in the forward hook ([1757be2](https://github.com/rjskene/pipeline/commit/1757be2b15efc67d489b9a66dd6446334e345cf2)), closes [#1443](https://github.com/rjskene/pipeline/issues/1443)
* **capture-agent-costs:** dedupe transcript usage by message.id in the backfill ([0d59979](https://github.com/rjskene/pipeline/commit/0d599798d9ab4562d6ac7eff1cf84697e2ba8e77)), closes [#1443](https://github.com/rjskene/pipeline/issues/1443)
* **check-capability-refusal:** name background-dispatch records async-dispatch ([b1c8962](https://github.com/rjskene/pipeline/commit/b1c8962a7e8ab3999912d1292a2bd6613970307a))
* **check-capability-refusal:** name background-dispatch records async-dispatch so auto-merge-gate stops warning unproven on every headless eval ([a7e7bd3](https://github.com/rjskene/pipeline/commit/a7e7bd340f8129ec13c76e86a183dba05fd0f6dd))
* **cost-latency-report:** correct Opus 4.8 pricing + price Claude 5 models ([b7937d5](https://github.com/rjskene/pipeline/commit/b7937d5ab120690d8fb7deda3e02cae96f9e7e8b))
* **cost-latency-report:** correct Opus 4.8 pricing + price Claude 5 models ([169d655](https://github.com/rjskene/pipeline/commit/169d655b886390e32b0ef2e475da0b8508cac33c))
* **cost:** dedupe transcript usage by message.id; emit turns and context bounds ([228ac25](https://github.com/rjskene/pipeline/commit/228ac254442eb75a0f1ab9f2ed4a7b5cb3210b75))
* **dispatch:** hoist the agent attribution key and restore the closing review in the split-role contract ([2ba8d1b](https://github.com/rjskene/pipeline/commit/2ba8d1b5614a58d58fb4a829ffdc504c194df90f))
* **evaluate-issue-pr:** declare ISSUE in a bash fence ([#1420](https://github.com/rjskene/pipeline/issues/1420)) ([1683242](https://github.com/rjskene/pipeline/commit/16832422ec9cb85108878bcd881f9ff7b092033c))
* **evaluate-issue-pr:** declare PR_NUM as required env in the relocated Step 6 fence ([#1444](https://github.com/rjskene/pipeline/issues/1444)) ([05acd33](https://github.com/rjskene/pipeline/commit/05acd3309185e3e5024166118b441826c37786fd))
* **evaluate-issue-pr:** read the plan evaluation's binding amendments in Step 1 ([#1440](https://github.com/rjskene/pipeline/issues/1440)) ([033aac3](https://github.com/rjskene/pipeline/commit/033aac3942cde68e0a4e35a8506f594387dd2d2e))
* **evaluate-issue-pr:** read the plan evaluation's binding amendments under plan-gate=annotate ([#1440](https://github.com/rjskene/pipeline/issues/1440)) ([6747ca9](https://github.com/rjskene/pipeline/commit/6747ca9af9a86d9c63e55763781d46e6c8990f33))
* **evaluate-issue-pr:** score Phase 1 against plan + carried amendments ([#1440](https://github.com/rjskene/pipeline/issues/1440)) ([d84aa4d](https://github.com/rjskene/pipeline/commit/d84aa4db91e168b40996203434e84f35cfa4d873))
* evaluation fixes for [#1360](https://github.com/rjskene/pipeline/issues/1360) — document hook-denials.jsonl in the fixture README ([8f8de8c](https://github.com/rjskene/pipeline/commit/8f8de8ced5fa7c427d33780e315ff7e46740e948))
* evaluation fixes for [#1361](https://github.com/rjskene/pipeline/issues/1361) — align docs/observability.md with the five-state token rule ([1a82bef](https://github.com/rjskene/pipeline/commit/1a82befa744b0f76dfb473dd776969603d1ba533))
* evaluation fixes for [#1387](https://github.com/rjskene/pipeline/issues/1387) — bind the hoisted attribution key to the Step 1b/2 dispatch sites above it ([4463364](https://github.com/rjskene/pipeline/commit/44633642b88f04ce199689493d37037775c87191))
* evaluation fixes for [#1389](https://github.com/rjskene/pipeline/issues/1389) — re-scrub roots after the --changed-only config source ([e0156cb](https://github.com/rjskene/pipeline/commit/e0156cbf9812b4149a2831b400806bb67be4fe38))
* evaluation fixes for [#1408](https://github.com/rjskene/pipeline/issues/1408) — same-second log-archive collision ([b609583](https://github.com/rjskene/pipeline/commit/b609583198ca602c610536a2a210e4015064968c))
* evaluation fixes for [#1409](https://github.com/rjskene/pipeline/issues/1409) — pin UserPromptSubmit survival under --hooks off ([6b0af96](https://github.com/rjskene/pipeline/commit/6b0af9692abe44d1d827ffae635b4f47d40b2fb5))
* evaluation fixes for [#1416](https://github.com/rjskene/pipeline/issues/1416) — WARN dedup must survive $(...) subshells ([cae42ca](https://github.com/rjskene/pipeline/commit/cae42ca285e9bce954aaef7952e54f51f621dbae))
* evaluation fixes for [#1418](https://github.com/rjskene/pipeline/issues/1418) — repair the mangled win32-sweep comment ([7f1c2fa](https://github.com/rjskene/pipeline/commit/7f1c2fa8f846a88be4b3d7f00bae606250e39131))
* evaluation fixes for [#1420](https://github.com/rjskene/pipeline/issues/1420) — stale Sonnet-default prose the flip left behind ([926e6a4](https://github.com/rjskene/pipeline/commit/926e6a48b87931f0170352cd484091cda8d2c1d0))
* evaluation fixes for [#1421](https://github.com/rjskene/pipeline/issues/1421) — restore the blank line before ## Campaign mode ([b5a16b8](https://github.com/rjskene/pipeline/commit/b5a16b8193e48886408a873cc923aa78c8710202))
* evaluation fixes for [#1428](https://github.com/rjskene/pipeline/issues/1428) — README still advertised the retired PATH D Sonnet default ([4d8ce8a](https://github.com/rjskene/pipeline/commit/4d8ce8aba449ec87e2ff46446485b8d53c6bacb3))
* evaluation fixes for [#1443](https://github.com/rjskene/pipeline/issues/1443) — refresh the stale schema_version=1 contract reference ([0e1c600](https://github.com/rjskene/pipeline/commit/0e1c600444b2ae8647443a3c8a354b43c759d86e))
* evaluation fixes for [#1444](https://github.com/rjskene/pipeline/issues/1444) — Step 9a exit code + Step 9b dangling ref ([eef320f](https://github.com/rjskene/pipeline/commit/eef320f743548420084cf74760afaa31d3884085))
* evaluation fixes for [#1445](https://github.com/rjskene/pipeline/issues/1445) — make case 22 hermetic against an exported PIPELINE_PROJECT_ROOT ([f986765](https://github.com/rjskene/pipeline/commit/f9867656d36b0352d610801e17ab6643043ebb4b))
* **execute:** PATH D execute defaults to opus like A/B/C ([f4cf483](https://github.com/rjskene/pipeline/commit/f4cf4837b1d24e55622026d59be2a02beb603ce6)), closes [#1428](https://github.com/rjskene/pipeline/issues/1428)
* **extractor:** asymmetric block terminators in bp_declared_lines ([#1388](https://github.com/rjskene/pipeline/issues/1388)) ([5ec7dc4](https://github.com/rjskene/pipeline/commit/5ec7dc493421a04ec8bd6a1536bff48fff7c1f4a))
* **fullsend:** classifier denial is a headless skip-step site ([#1449](https://github.com/rjskene/pipeline/issues/1449)) ([cb19879](https://github.com/rjskene/pipeline/commit/cb1987975b981bf397358d1be7b1175bad87dbbc))
* **fullsend:** keep the greenlight-gate clause at the PR-eval dispatch site ([#1444](https://github.com/rjskene/pipeline/issues/1444)) ([101b5f2](https://github.com/rjskene/pipeline/commit/101b5f26aba21026de0fb34e62b0f66260167e81))
* **fullsend:** lifecycle label flips through a script; classifier denials are a headless skip-step site ([8e8b759](https://github.com/rjskene/pipeline/commit/8e8b75955772d8d0444328f8e9472284699ea1f8))
* **fullsend:** route lifecycle label flips through transition-issue.sh ([#1449](https://github.com/rjskene/pipeline/issues/1449)) ([7247d88](https://github.com/rjskene/pipeline/commit/7247d88c81b32b783ca97b6a7fac5fbca1af8a88))
* **headless:** never yield at CI wait — foreground poll rule + orchestrator-scoped Stop guard ([512aa26](https://github.com/rjskene/pipeline/commit/512aa269616e99dd824ee33a8ab42d4003f5edc1))
* **hooks:** admit the release promotion PR in enforce-base-branch ([#1356](https://github.com/rjskene/pipeline/issues/1356)) ([71b377d](https://github.com/rjskene/pipeline/commit/71b377d3584f281235869f804ba911ee098b9b7b))
* **hooks:** deny headless fullsend Stop while the slate is unfinished ([#1424](https://github.com/rjskene/pipeline/issues/1424)) ([895b7ab](https://github.com/rjskene/pipeline/commit/895b7ab88590547180af67dff3fcc01455df8f1a))
* **hooks:** enforce-base-branch denies the staging → main release promotion PR ([750a1f4](https://github.com/rjskene/pipeline/commit/750a1f49b67747d4a8c8bb53a6c69b96a32c6405))
* **hooks:** key the queue file on a per-call id the operator can correlate ([276b55c](https://github.com/rjskene/pipeline/commit/276b55c47741c980f55776700b0828ce3c6afb0d))
* **hooks:** name fetch-attachments subcommand in attachment deny message ([#1357](https://github.com/rjskene/pipeline/issues/1357)) ([599f2d2](https://github.com/rjskene/pipeline/commit/599f2d2829f9f262c5a3f5235599dd78f4cef85e))
* **hooks:** resolve hook-denials log to the main checkout from a linked worktree ([#1380](https://github.com/rjskene/pipeline/issues/1380)) ([5845705](https://github.com/rjskene/pipeline/commit/584570583cfc9b21d80bbf4e4421748144d85234))
* **hooks:** restrict_paths skips the lone "/" candidate ([#1372](https://github.com/rjskene/pipeline/issues/1372)) ([5d4cfde](https://github.com/rjskene/pipeline/commit/5d4cfde7951b9ea77e9af238c96bc9de8466117c))
* **hooks:** restrict_paths skips the lone "/" candidate (python heredoc string / pathlib join false positive) ([82b8447](https://github.com/rjskene/pipeline/commit/82b8447b48ee166b757c013073ee9f56821ea575))
* **observability:** hook denials from linked worktrees land in the main-checkout log ([c2d2d44](https://github.com/rjskene/pipeline/commit/c2d2d44e8d14e776197aee3f70fb1421f3dfdb37))
* **permission-bridge:** flag malformed queue rows in pending ([#1426](https://github.com/rjskene/pipeline/issues/1426)) ([5e3e802](https://github.com/rjskene/pipeline/commit/5e3e8022bb84b48a0fac25fbc38e7f9a9c1c0c50))
* **permission-bridge:** inert on non-PermissionRequest payloads; scrub the bridge dir from the test-suite env ([edb36e5](https://github.com/rjskene/pipeline/commit/edb36e52ac9eb4f0280dfa30e8a35575c41630de))
* **permission-bridge:** make the hook inert on non-PermissionRequest payloads ([#1426](https://github.com/rjskene/pipeline/issues/1426)) ([559291a](https://github.com/rjskene/pipeline/commit/559291a40576eb42b675547bde95e4bd610df152))
* **pr-eval-preflight:** close the review's data-loss, wedge and hang paths ([#1445](https://github.com/rjskene/pipeline/issues/1445)) ([158427c](https://github.com/rjskene/pipeline/commit/158427cfaa27d6c404874c263641a7bcbb1f741e))
* **review:** bind the fullsend scope check to the invoked command ([#1424](https://github.com/rjskene/pipeline/issues/1424)) ([66919ec](https://github.com/rjskene/pipeline/commit/66919ec4d7bf079c5f649a1e9e7bbe2a7bf76330))
* **review:** label-to-PATH precedence is A &gt; D &gt; C &gt; B ([#1452](https://github.com/rjskene/pipeline/issues/1452)) ([53f9372](https://github.com/rjskene/pipeline/commit/53f93723a183d265b2010242c26d8f34e8a1f007))
* **review:** make 9j non-vacuous and cover the per-issue slate arms ([#1424](https://github.com/rjskene/pipeline/issues/1424)) ([be0427f](https://github.com/rjskene/pipeline/commit/be0427f620343482c3adfae998db26c69d071b6b))
* **review:** make the gate's stated contract true for non-object payloads ([#1426](https://github.com/rjskene/pipeline/issues/1426)) ([1fad5c1](https://github.com/rjskene/pipeline/commit/1fad5c1313d1dfec5945fe37e41d7f33736c2571))
* **review:** name the label transition in the GATE=single approve arm ([#1429](https://github.com/rjskene/pipeline/issues/1429)) ([29e4166](https://github.com/rjskene/pipeline/commit/29e4166d5be587c0466c83c0dad4159d47e8ee4a))
* **review:** record the gated tool name in the queue file ([#1426](https://github.com/rjskene/pipeline/issues/1426)) ([fce21a8](https://github.com/rjskene/pipeline/commit/fce21a89fe4c44350e848f1e4b821df70172a3fd))
* **review:** reject an empty --from instead of emitting from= ([#1449](https://github.com/rjskene/pipeline/issues/1449)) ([92eae86](https://github.com/rjskene/pipeline/commit/92eae86c421cf46d61db1e34f4f79a6142533cb8))
* **review:** resync a pre-dedupe orchestrator baseline instead of wedging the session ([58e0bc0](https://github.com/rjskene/pipeline/commit/58e0bc0999d7afb649e207c79a7daa157b3dde2a)), closes [#1443](https://github.com/rjskene/pipeline/issues/1443)
* **review:** scope the ci-wait never-Monitor clause to the orchestrator ([#1424](https://github.com/rjskene/pipeline/issues/1424)) ([13f5e9f](https://github.com/rjskene/pipeline/commit/13f5e9f853d9160c5ccc525b0c2086d2929e58e0))
* **review:** state --recompute as a PARTIAL correction, not a full one ([9e0a3ee](https://github.com/rjskene/pipeline/commit/9e0a3ee02d2271e14cc251c0631984622db205e4)), closes [#1443](https://github.com/rjskene/pipeline/issues/1443)
* **review:** treat a merged slate issue as finished even with stale pr-open ([#1424](https://github.com/rjskene/pipeline/issues/1424)) ([61457c5](https://github.com/rjskene/pipeline/commit/61457c5f694166d584a99d47fdb7fab8c808c424))
* **review:** two-stage fail-closed PR derivation in the wave loops ([#1452](https://github.com/rjskene/pipeline/issues/1452)) ([4830c14](https://github.com/rjskene/pipeline/commit/4830c14149b4d0ef5557daab295fc676bbf65313))
* **routing:** backticked path tokens are not edit edges nor high-uncertainty signal ([#1381](https://github.com/rjskene/pipeline/issues/1381)) ([8c0667c](https://github.com/rjskene/pipeline/commit/8c0667c4b5957189070c2cb353d24d7e5b1d46b4))
* **routing:** strip backticked path tokens before the carve-out match ([#1381](https://github.com/rjskene/pipeline/issues/1381)) ([3728ba0](https://github.com/rjskene/pipeline/commit/3728ba0e425cb0636b7ab153256120be07d277f5))
* **run-retro:** date the cycle window from the prior cycle comment so Step-1 rows render; timestamp-granular window; drop friction/compactions ([d6f3911](https://github.com/rjskene/pipeline/commit/d6f3911b0218134e4683dc550509bcaeb95a903f))
* **run-retro:** date the cycle window from the prior cycle comment, timestamp-granular headers, drop friction/compactions ([abcb360](https://github.com/rjskene/pipeline/commit/abcb360fd04422a4bab3328c1c513231f4ab47d9)), closes [#1396](https://github.com/rjskene/pipeline/issues/1396)
* scope the hooks-removal invariant to tracked files and record the accepted deny-class regression ([#1418](https://github.com/rjskene/pipeline/issues/1418)) ([dd3dab4](https://github.com/rjskene/pipeline/commit/dd3dab409ba916e65ed98dfb057f555e98ba84d4))
* **setup-worktree:** default PIPELINE_SYNC_* knobs so a pre-knob pipeline.config no longer aborts worktree setup ([7f3b056](https://github.com/rjskene/pipeline/commit/7f3b056413239ceefa7e2b3b00676274865c2594))
* **setup-worktree:** default PIPELINE_SYNC_* knobs to avoid unbound-variable abort ([95b58e3](https://github.com/rjskene/pipeline/commit/95b58e3df43b910637ba758dd5aa17c103a49d69)), closes [#1368](https://github.com/rjskene/pipeline/issues/1368)
* **skills:** close the four closing-review must-fixes ([#1444](https://github.com/rjskene/pipeline/issues/1444)) ([41e8bd0](https://github.com/rjskene/pipeline/commit/41e8bd089fb377e0d206a3da460b35f87f419689))
* state the measured auto-mode gap; harden the bridge ([#1421](https://github.com/rjskene/pipeline/issues/1421)) ([4a2509f](https://github.com/rjskene/pipeline/commit/4a2509ffa9a55f4cef49f41649ecf239254e50be))
* **test-runner:** scrub inherited project/plugin roots ([#1389](https://github.com/rjskene/pipeline/issues/1389)) ([21d53bd](https://github.com/rjskene/pipeline/commit/21d53bdf591f949a3f8d5537c64e2861fa9af251))
* **test-runner:** scrub inherited project/plugin roots per invocation ([7f8f303](https://github.com/rjskene/pipeline/commit/7f8f303b30692be1006abfbe685e6209dcea6e95)), closes [#1389](https://github.com/rjskene/pipeline/issues/1389)
* **test-suite:** scrub the permission-bridge env from the suite ([#1426](https://github.com/rjskene/pipeline/issues/1426)) ([112bf08](https://github.com/rjskene/pipeline/commit/112bf0845a27bf7380fdb377d7d263947d34475a))
* **tests:** assemble the retired knob name from a prefix in the skills lane guard ([#1420](https://github.com/rjskene/pipeline/issues/1420)) ([d672dc5](https://github.com/rjskene/pipeline/commit/d672dc594011f623fff6867a84eccdc9c5110f4e))
* **tests:** replace printf|grep -q pipes with herestrings to kill SIGPIPE flake under pipefail ([44ab065](https://github.com/rjskene/pipeline/commit/44ab0658e9fe14612e507bd28e158621fb306ffc))
* **tests:** replace printf|grep -q pipes with herestrings to kill SIGPIPE flake under pipefail ([e9ee094](https://github.com/rjskene/pipeline/commit/e9ee094c36a5d829fd013ae4808ca2b530957c61))
* **token-usage-lib:** dedupe transcript usage by message.id; emit turns + ctx bounds ([08db4fa](https://github.com/rjskene/pipeline/commit/08db4fa7dc46d6959c4cc58fb4f514bad633e715)), closes [#1443](https://github.com/rjskene/pipeline/issues/1443)
* **waves:** harvest body paths from declared sections only ([246f29e](https://github.com/rjskene/pipeline/commit/246f29ec9498a5ad4f7bbfe15073e30ee078e5b8))
* **waves:** harvest body paths from declared sections only ([7acd71d](https://github.com/rjskene/pipeline/commit/7acd71d4269f5d0098ab83e8696ad0daead93ed1))
* **worktree:** create .claude/scratch/ in path-c leaf worktrees ([3e8359e](https://github.com/rjskene/pipeline/commit/3e8359ea88c23495064b72ab1d505e51daf4ec39)), closes [#1382](https://github.com/rjskene/pipeline/issues/1382)
* **worktree:** create .claude/scratch/ unconditionally in setup-worktree.sh ([adb78b3](https://github.com/rjskene/pipeline/commit/adb78b3795cfefcb27a698792e6e588a972e17ac)), closes [#1382](https://github.com/rjskene/pipeline/issues/1382)
* **worktree:** setup-worktree.sh always creates .claude/scratch/ in the new worktree ([b71577d](https://github.com/rjskene/pipeline/commit/b71577d84dcbc53e0a3725a7aadbc0317c0b145f))


### Miscellaneous Chores

* promote staging to main ([e744e7c](https://github.com/rjskene/pipeline/commit/e744e7cdd6fe3414860a500ec687dfb02814e23c))

## [0.23.26](https://github.com/rjskene/pipeline/compare/v0.23.25...v0.23.26) (2026-09-21)


### Features

* **config:** document PIPELINE_LOGS_RETENTION_DAYS ([98f583d](https://github.com/rjskene/pipeline/commit/98f583dec63a432e9243e0077e499bad5acc22bb))
* **filter-trusted-comments:** add --json mode emitting trusted-only comments ([f0a6206](https://github.com/rjskene/pipeline/commit/f0a6206d9b6f46a091c800279eca43591bd0346a))
* **filter-trusted-comments:** add fetch-attachments subcommand ([#1340](https://github.com/rjskene/pipeline/issues/1340)) ([4b1caf1](https://github.com/rjskene/pipeline/commit/4b1caf19b1b3694e91e71862f85ec75f5af88e0a))
* **hooks:** add fail-open _deny_log helper ([9703511](https://github.com/rjskene/pipeline/commit/970351110646c587729b15a13bcacf8f8f8a0f57))
* **hooks:** command_mask shared heredoc/quoted-operand masking helper ([#1321](https://github.com/rjskene/pipeline/issues/1321)) ([443a39e](https://github.com/rjskene/pipeline/commit/443a39e0bae0d958c36960e611df944f9daea90d))
* **hooks:** log denials from restrict_paths, ci-wait and path-c guards ([474666f](https://github.com/rjskene/pipeline/commit/474666f81ec70c0cc86dceb6b6868604d41d7dd0))
* **hooks:** log denials from the four command-scanning guards ([97547d5](https://github.com/rjskene/pipeline/commit/97547d5d5baabeb2b95a61fac8d63026a5315253))
* **hooks:** log PreToolUse denials to hook-denials.jsonl ([#1352](https://github.com/rjskene/pipeline/issues/1352)) ([c0c0d3f](https://github.com/rjskene/pipeline/commit/c0c0d3f9a9cf528621c4fed0e4e9d729a5cf6e5f))
* **logs:** add prune-logs.sh retention pass ([ec93e53](https://github.com/rjskene/pipeline/commit/ec93e53e23957dfc62b233beb8ed80738d9bcdf8))
* **logs:** prune-logs.sh retention pass for .claude/logs ([#1353](https://github.com/rjskene/pipeline/issues/1353)) ([838580b](https://github.com/rjskene/pipeline/commit/838580be09bec29080cbb2a6131bfaa0d04335d0))
* **run-test-suite:** --changed-only runs the diff's touched + subject tests ([#1334](https://github.com/rjskene/pipeline/issues/1334)) ([9197367](https://github.com/rjskene/pipeline/commit/91973676143ec4ee440685323da491c7056eb152))
* **run-test-suite:** --changed-only runs the diff's touched + subject tests; execute Step 6b uses it when base CI is green ([f045d69](https://github.com/rjskene/pipeline/commit/f045d69d3107ec60d71bfc0ba33b18921389fe77))
* **status:** relay prune-logs dry-run summary in housekeeping ([f8c558f](https://github.com/rjskene/pipeline/commit/f8c558f272894e76fae95b52c6736f097d8532ed))
* **test-suite:** fail the run when a test leaks a worktree or branch ([#1316](https://github.com/rjskene/pipeline/issues/1316)) ([2c45c0b](https://github.com/rjskene/pipeline/commit/2c45c0bf761987268d37dfd2e13ca83b8aa9ca47))


### Bug Fixes

* **calib:** disable the print-mode background wait ceiling in the calibration launch ([98ff345](https://github.com/rjskene/pipeline/commit/98ff3453c3da900c55c8d6faa0b608f5aa87e4c3)), closes [#1306](https://github.com/rjskene/pipeline/issues/1306)
* **calibration-run:** --reset closes open sandbox PRs and deletes remote feature branches ([deae301](https://github.com/rjskene/pipeline/commit/deae3018eb35a2f4cb98ab9186670b9b132b4e32)), closes [#1333](https://github.com/rjskene/pipeline/issues/1333)
* **calibration-run:** --reset closes open sandbox PRs and deletes remote feature branches (backlog [#51](https://github.com/rjskene/pipeline/issues/51)) ([6ff374f](https://github.com/rjskene/pipeline/commit/6ff374f64eb43b0e24ef0d1acca5c941c4a5956b))
* **comment-trust:** route fullsend Step 1a / plan-issue Step 3b attachment ingest through filter-trusted-comments.sh fetch-attachments (backlog [#46](https://github.com/rjskene/pipeline/issues/46)) ([5c3e67b](https://github.com/rjskene/pipeline/commit/5c3e67b41c10f833ecac7f107e137de4ba064814))
* evaluation fixes for [#1282](https://github.com/rjskene/pipeline/issues/1282) — keep the Windows scratchpad substring arm off the POSIX branch ([bece1be](https://github.com/rjskene/pipeline/commit/bece1bec59c2bb942a50f19e2e33a9f529b5874e))
* evaluation fixes for [#1321](https://github.com/rjskene/pipeline/issues/1321) — close backslash-alias, xargs and brace/glob escapes around the head anchor and the temp carve-out ([5548d3a](https://github.com/rjskene/pipeline/commit/5548d3ab752dbfa34ea9ab277b0e865c3f67a108))
* evaluation fixes for [#1323](https://github.com/rjskene/pipeline/issues/1323) — assemble braced token by concatenation so the legacy-placeholder guard does not misfire ([38b1c01](https://github.com/rjskene/pipeline/commit/38b1c01e476b35349988c041d43c0415e6ff4e5c))
* evaluation fixes for [#1327](https://github.com/rjskene/pipeline/issues/1327) — co-locate command_mask.py in the phase2-coexistence sandbox ([fa1bfaa](https://github.com/rjskene/pipeline/commit/fa1bfaab34317d892be7d4307a6144583bef09f1))
* evaluation fixes for [#1334](https://github.com/rjskene/pipeline/issues/1334) — anchor --changed-only at $PWD/tests; unbreak identity-guard regex ([c36447c](https://github.com/rjskene/pipeline/commit/c36447c2d9370a02fe206ded2247686bda5cd4bf))
* evaluation fixes for [#1339](https://github.com/rjskene/pipeline/issues/1339) — fixture scanner skips itself so scenario 11 fails on the marker, not self-trip ([177503c](https://github.com/rjskene/pipeline/commit/177503c73f7a47291cce6111d31cca7b255f851a))
* evaluation fixes for [#1342](https://github.com/rjskene/pipeline/issues/1342) — pin fetch-issue-attachments continuation shape (Case Y) in test-enforce-comment-trust.sh ([23da13e](https://github.com/rjskene/pipeline/commit/23da13e92cf9cb47e9502441b8427c5536cf391c))
* evaluation fixes for [#1346](https://github.com/rjskene/pipeline/issues/1346) — re-pin the median controls to the 10-record fixture ([02a9778](https://github.com/rjskene/pipeline/commit/02a9778ab074ce782a38023cc024aceaeebfd949))
* evaluation fixes for [#1347](https://github.com/rjskene/pipeline/issues/1347) — check both negation cues independently ([391226d](https://github.com/rjskene/pipeline/commit/391226dc6953e745a84626ba57bc4ccdb7612d00))
* **headless:** disable the print-mode background wait ceiling in the calibration launch ([4137d18](https://github.com/rjskene/pipeline/commit/4137d18b077975ea2cdd15adffbcb87ca975ef52))
* **hooks:** argument-position matching in block_deletions / enforce-comment-trust / restrict_paths ([19d2ef6](https://github.com/rjskene/pipeline/commit/19d2ef613bc7f40552e28a8e3b0f45fe84531d78))
* **hooks:** block_deletions allows recursive removal of literal .claude/scratch/ paths; eval skills prescribe scratch fixtures with literal-path cleanup ([5c50477](https://github.com/rjskene/pipeline/commit/5c5047706fab6910dd10b090f1e0c12aea3538f5))
* **hooks:** block_deletions exits 2 so Claude Code actually denies ([819314e](https://github.com/rjskene/pipeline/commit/819314edc88d80137c95aac85631160fe0adc9d7)), closes [#1294](https://github.com/rjskene/pipeline/issues/1294)
* **hooks:** block_deletions matches verbs in command-word position on masked text; temp-scoped rm allowed ([#1321](https://github.com/rjskene/pipeline/issues/1321)) ([ebddd03](https://github.com/rjskene/pipeline/commit/ebddd039e47331066ab74f42513fb1847bb14c00))
* **hooks:** carve out literal .claude/scratch/&lt;sub&gt; paths in block_deletions ([7ce7a32](https://github.com/rjskene/pipeline/commit/7ce7a328bb2ea7ba4b13aeb2755ea17fd56bd952)), closes [#1335](https://github.com/rjskene/pipeline/issues/1335)
* **hooks:** check-ci-skip-markers exits 2 on BLOCKED ([fcd14ed](https://github.com/rjskene/pipeline/commit/fcd14edc48e3b4ebb0e99fa7f04aaa4162487d13)), closes [#1294](https://github.com/rjskene/pipeline/issues/1294)
* **hooks:** command_mask segments() drops backslash-newline continuations so enforce-base-branch / enforce-comment-trust see the real command head ([a377ea5](https://github.com/rjskene/pipeline/commit/a377ea5a298fedbadd48232d649296595734721e))
* **hooks:** elide backslash-newline continuation in command_mask segments() ([8ce1d01](https://github.com/rjskene/pipeline/commit/8ce1d015eba7ffad7984297a40968145d9c727f7)), closes [#1342](https://github.com/rjskene/pipeline/issues/1342)
* **hooks:** enforce-base-branch exits 2 on BLOCKED ([4d4f26b](https://github.com/rjskene/pipeline/commit/4d4f26be39111afb589ee33eee8b5f685ab23a97)), closes [#1294](https://github.com/rjskene/pipeline/issues/1294)
* **hooks:** enforce-base-branch.py accepts the unexpanded PIPELINE_BASE_BRANCH token ([5c36b16](https://github.com/rjskene/pipeline/commit/5c36b16786ddb99921f11d619f7c1ed63ecacf00))
* **hooks:** enforce-base-branch.py accepts the unexpanded PIPELINE_BASE_BRANCH token ([fa9d7c6](https://github.com/rjskene/pipeline/commit/fa9d7c6fa051569ca5ef781c33dc259bbff8c0f1)), closes [#1323](https://github.com/rjskene/pipeline/issues/1323)
* **hooks:** enforce-base-branch.py decides from the command head, not raw text ([#1327](https://github.com/rjskene/pipeline/issues/1327)) ([2d7f09f](https://github.com/rjskene/pipeline/commit/2d7f09f1329d2f6d67072344b7b6a1054072369f))
* **hooks:** enforce-base-branch.py decides from the command head, not raw text (command_mask.py) ([95dea65](https://github.com/rjskene/pipeline/commit/95dea652433f50dec3880bbb893e01c63c597d0e))
* **hooks:** enforce-comment-trust decides from dequoted segments, not raw text ([#1321](https://github.com/rjskene/pipeline/issues/1321)) ([0b6d2c0](https://github.com/rjskene/pipeline/commit/0b6d2c07f8bda3d3389f354e04164d8329336741))
* **hooks:** enforce-comment-trust exits 2 on BLOCKED ([ecfa36d](https://github.com/rjskene/pipeline/commit/ecfa36dbe6276c47d15a07691dd0a770f21f2f8c)), closes [#1294](https://github.com/rjskene/pipeline/issues/1294)
* **hooks:** exit 2 on BLOCKED so the four PreToolUse guards actually deny ([bce8bd5](https://github.com/rjskene/pipeline/commit/bce8bd5410c0988ae6ea1114ac34c5f4417b5db2))
* **hooks:** make the _deny_log import itself fail-open ([1d1f6ba](https://github.com/rjskene/pipeline/commit/1d1f6ba750c4851f81a93a46c55c4bd1fc00bed7))
* **hooks:** restrict_paths skips awk/sed program operands like grep patterns ([#1321](https://github.com/rjskene/pipeline/issues/1321)) ([b9bbdab](https://github.com/rjskene/pipeline/commit/b9bbdabcfd48fc689f6f8ac1f0ca3d191c4e58ab))
* **hooks:** restrict_paths stops blocking path-shaped text, the Linux scratchpad and read-only settings loads ([1a4b4c6](https://github.com/rjskene/pipeline/commit/1a4b4c67483ceb8e8835a371c37c490e84110503))
* **plan-waves:** drop glob tokens and negated mentions from body-path extraction ([7424716](https://github.com/rjskene/pipeline/commit/74247161f9bad6b413dd1a0d2b3bab9cc2afa0ff))
* **plan-waves:** drop glob tokens and negated mentions; noglob wave comparisons ([0c3c3ba](https://github.com/rjskene/pipeline/commit/0c3c3ba54d60bf070e144a3aefefbdd558866372))
* **plan-waves:** set -f to block pathname expansion in wave comparisons ([f2a59ac](https://github.com/rjskene/pipeline/commit/f2a59ac87866bd355df2076eae8c3e2e1e51b756))
* **restrict-paths:** scan only real path arguments, add the Linux scratchpad layout, gate inline settings reads on write intent ([16b0bc6](https://github.com/rjskene/pipeline/commit/16b0bc617154e54cdca97abc3f30f2260dfe9b7e))
* **review:** tighten leak-guard header wording on REPO_ROOT vs the shared repo ([4b0b51d](https://github.com/rjskene/pipeline/commit/4b0b51d1a9f715f8472df4b9d968d2f4ff0bc130)), closes [#1316](https://github.com/rjskene/pipeline/issues/1316)
* **run-retro:** collapse forward/retroactive agent_id pairs in cost rollup ([1ec8d6e](https://github.com/rjskene/pipeline/commit/1ec8d6ee24217d4962b1416141407fa2e17523c5))
* **run-retro:** collapse forward/retroactive agent_id pairs in cost rollup ([f33b729](https://github.com/rjskene/pipeline/commit/f33b729fc57496225ef2e3743445396cf89df99f)), closes [#1346](https://github.com/rjskene/pipeline/issues/1346)
* **run-test-suite:** --changed-only always selects tests-dir scanner tests when the diff touches tests/ ([6ac056b](https://github.com/rjskene/pipeline/commit/6ac056b0a1f403e332919a4e5053730a3849cc4a))
* **run-test-suite:** --changed-only always selects tests-dir scanner tests when the diff touches tests/ (backlog [#65](https://github.com/rjskene/pipeline/issues/65)) ([59668fb](https://github.com/rjskene/pipeline/commit/59668fb21af77b4adc588cd603f7c1618ca8c5b3))
* **skills:** route the seven comment fetches through filter-trusted-comments.sh --json ([1b0fba6](https://github.com/rjskene/pipeline/commit/1b0fba672abe555c743c818aef2602cdaa489adb))
* **skills:** route the seven hard-denied comment fetches through filter-trusted-comments.sh --json ([6d5cdbf](https://github.com/rjskene/pipeline/commit/6d5cdbfc3e935d9ed5e3026d424a51b1af86454d))
* **tests:** peel PIPELINE_TRUST_PROFILE from the drift allowlist ([10a6cda](https://github.com/rjskene/pipeline/commit/10a6cdad8e88c35993894d67a054a59edb36a4bb))
* **tests:** pin PIPELINE_PROJECT_ROOT on every fixture setup-worktree.sh invocation ([2029414](https://github.com/rjskene/pipeline/commit/202941440a963de7ebd596fe45fd01277513c930)), closes [#1316](https://github.com/rjskene/pipeline/issues/1316)
* **tests:** setup-worktree fixture tests leak live worktrees when PIPELINE_PROJECT_ROOT is exported; post-suite leak guard ([c72ed0b](https://github.com/rjskene/pipeline/commit/c72ed0bbbd8136c5d869eac2ae506dc1596d1876))

## [0.23.25](https://github.com/rjskene/pipeline/compare/v0.23.24...v0.23.25) (2026-09-08)


### Features

* **auto-merge-gate:** block greenlight on block-capability-refused ([b5c5896](https://github.com/rjskene/pipeline/commit/b5c58965e822bf4f0edc49bc7eaf3bb685dd1021)), closes [#1233](https://github.com/rjskene/pipeline/issues/1233)
* **evaluate:** execute the plan's predicted RED instead of reasoning about it ([#1224](https://github.com/rjskene/pipeline/issues/1224)) ([a0cfedc](https://github.com/rjskene/pipeline/commit/a0cfedc9cc0bba591576d36dded910482cd8e0bd))
* **fullsend:** run the clean-main check per dispatch so leaks are attributed to their agent ([7505ee5](https://github.com/rjskene/pipeline/commit/7505ee500167a36a2662575d8c950e4c3bf8fcb3))
* **guards:** add CAPABILITY-REFUSED sentinel detector + auto-merge gate ([579fed0](https://github.com/rjskene/pipeline/commit/579fed078042424cdfab6cd9701e2f395d3155ea))
* **guards:** add issue-scoped CAPABILITY-REFUSED sentinel detector ([665447f](https://github.com/rjskene/pipeline/commit/665447f3347adcf08f92dea8aa9b4ab6e75bf34c)), closes [#1233](https://github.com/rjskene/pipeline/issues/1233)
* **plan:** attribute Skill-mandating tasks to the PR-opening role ([4211870](https://github.com/rjskene/pipeline/commit/421187017827251fde0755fddb7cbe4b732d4509))
* **plan:** attribute Skill-mandating tasks to the PR-opening role ([#1225](https://github.com/rjskene/pipeline/issues/1225)) ([d6df717](https://github.com/rjskene/pipeline/commit/d6df717dbe26240a7c0cc506a1d99a77ca23635c))
* **plan:** require a per-task RED/GREEN ledger in the plan template ([#1224](https://github.com/rjskene/pipeline/issues/1224)) ([3f527cb](https://github.com/rjskene/pipeline/commit/3f527cb72ab925e51fbacaea8ef739280b4fc2f5))
* RED/GREEN ledger contract for split-role plans ([#1224](https://github.com/rjskene/pipeline/issues/1224)) ([f626ef4](https://github.com/rjskene/pipeline/commit/f626ef44adbf02a5af7a309d9a7d38ddf6a557c0))
* **scripts:** add shared body-path extractor helper ([#1239](https://github.com/rjskene/pipeline/issues/1239)) ([a658466](https://github.com/rjskene/pipeline/commit/a6584661b5e38af466fceab933250e47d8b4cd2d))
* **status:** --label filter flag on /pipeline:status and --table ([7cce35c](https://github.com/rjskene/pipeline/commit/7cce35cd3e044c4fc32c4d73f29154e7ed06ec9f))
* **status:** add --label filter to /pipeline:status ([ee9837b](https://github.com/rjskene/pipeline/commit/ee9837bad082cba628e05d6bed3d9599d0a8149d))
* **status:** add filter-issues-by-label.sh label-OR filter for the status set ([fbaf6c6](https://github.com/rjskene/pipeline/commit/fbaf6c603a0e36cfa15c0d12d6d8881d6dfc9dec))
* **verify-execute-completion:** add per-dispatch clean-main attribution (--since/--clean-main-baseline) ([1cf3617](https://github.com/rjskene/pipeline/commit/1cf3617dcb84d4e82c410b1a098d997f232c0da6))


### Bug Fixes

* **auto-merge-gate:** name the resolved sources path in the unproven WARN ([#1246](https://github.com/rjskene/pipeline/issues/1246)) ([dcb937b](https://github.com/rjskene/pipeline/commit/dcb937bfd9c7a9ecdeb439b47bfe641a502332af))
* **capability-refusal:** resolve sources dir against the main checkout ([#1246](https://github.com/rjskene/pipeline/issues/1246)) ([889e315](https://github.com/rjskene/pipeline/commit/889e31575e417bc89f365c5415e43fe927aea605))
* **capability-refusal:** resolve sources dir against the main checkout ([#1246](https://github.com/rjskene/pipeline/issues/1246)) ([e7b530d](https://github.com/rjskene/pipeline/commit/e7b530d331bd64ff7a4ad8fa43a167fbab780d2e))
* **check-branch-cruft:** diff against origin/&lt;base&gt;, not stale local ref ([53862e9](https://github.com/rjskene/pipeline/commit/53862e9b7b99c094583c580b25d788da5e4c41ab)), closes [#1231](https://github.com/rjskene/pipeline/issues/1231)
* **check-branch-cruft:** diff against the origin base ref instead of the stale local base ref ([5d15e17](https://github.com/rjskene/pipeline/commit/5d15e1750358bce244e4b5d422f632722100ab97))
* **dispatch:** forbid attributing a misplaced write to a hypothesised concurrent writer ([f5a01ba](https://github.com/rjskene/pipeline/commit/f5a01ba69ac3dd2cbba06632a0407dffd61f5012))
* **dispatch:** resolve tdd-implementer subagent_type to plugin namespace ([d81cf87](https://github.com/rjskene/pipeline/commit/d81cf87ef80fa840c9b31cdde0c2176bfc94c14a))
* **dispatch:** resolve tdd-implementer subagent_type to plugin namespace ([#1238](https://github.com/rjskene/pipeline/issues/1238)) ([22b3ae8](https://github.com/rjskene/pipeline/commit/22b3ae803a131d3f43d14829d8d1ab4cceb09810))
* **dispatch:** state the subagent_type namespacing convention and attribute clean-main leaks per dispatch ([7800ab1](https://github.com/rjskene/pipeline/commit/7800ab17bffb64da2feb89bf1b446c8cd0984977))
* **eval-stages:** anchor plan selection on the trusted comment subset ([#1251](https://github.com/rjskene/pipeline/issues/1251)) ([9159fa4](https://github.com/rjskene/pipeline/commit/9159fa428815673b841f89bd1cddfde62a843b20))
* **evaluate-issue-plan:** anchor plan selection on the trusted comment subset ([#1251](https://github.com/rjskene/pipeline/issues/1251)) ([8715972](https://github.com/rjskene/pipeline/commit/8715972ed42aa9f4d1697ece127bc0166316b388))
* **evaluate-issue-pr:** anchor plan selection on the trusted comment subset ([#1251](https://github.com/rjskene/pipeline/issues/1251)) ([14c6339](https://github.com/rjskene/pipeline/commit/14c63398e641165502157059a551d15c88bb7d9c))
* **evaluate-issue-pr:** harden Step 11.2b shared-tests awk parser (CRLF, region bound) ([0e4844d](https://github.com/rjskene/pipeline/commit/0e4844ddeb43a6bfc4ef6615a20b88ca845c6a89))
* **evaluate-issue-pr:** harden Step 11.2b shared-tests carve-out parser + pin anchored-selector regression ([5938759](https://github.com/rjskene/pipeline/commit/59387593fac7a3f5890d8cfcae5fe7fded4563e3))
* **evaluate-issue-pr:** mirror the SINGLE-bash-command directive on the plan fetch ([#1253](https://github.com/rjskene/pipeline/issues/1253)) ([4b03207](https://github.com/rjskene/pipeline/commit/4b03207661a9ee5e66a524b93b316d2ff4731559))
* **evaluate-issue-pr:** thread worktree-aware capability-refusal sources ([#1246](https://github.com/rjskene/pipeline/issues/1246)) ([827549e](https://github.com/rjskene/pipeline/commit/827549e032801487db624bf148fd1e8b7ef96bad))
* evaluation fixes for [#1263](https://github.com/rjskene/pipeline/issues/1263) — don't drop bullets after a blank line in the shared-tests region ([b4b4e82](https://github.com/rjskene/pipeline/commit/b4b4e82ee1a32c50499a009062f4d773bbc02e09))
* **execute-issue-plan:** route the plan fetch through the trust-then-anchor block ([#1253](https://github.com/rjskene/pipeline/issues/1253)) ([62ecbd2](https://github.com/rjskene/pipeline/commit/62ecbd26b0994b1477af1160c7a06a85b051b2fa))
* **execute-issue-plan:** route the plan fetch through the trust-then-anchor block ([#1253](https://github.com/rjskene/pipeline/issues/1253)) ([85156e5](https://github.com/rjskene/pipeline/commit/85156e57fba02be4a9b991295d64283305a9f0c0))
* **execute-issue-plan:** select the plan comment by anchored heading, not substring ([010fb86](https://github.com/rjskene/pipeline/commit/010fb8671876ed5f9aa3e13efff44a5600caa7f8))
* **execute-issue-plan:** select the plan comment by anchored heading, not substring ([9dc35e9](https://github.com/rjskene/pipeline/commit/9dc35e9e8463afa05a74cb387f11356dbdb665a0)), closes [#1247](https://github.com/rjskene/pipeline/issues/1247)
* **log-subagent:** source leaf result text from PostToolUse content blocks ([b715245](https://github.com/rjskene/pipeline/commit/b71524580e0720c4843043c1016cf0c2b4712a44)), closes [#1233](https://github.com/rjskene/pipeline/issues/1233)
* **path-b-execute-eligible:** inherit path normalization from the shared extractor ([#1239](https://github.com/rjskene/pipeline/issues/1239)) ([b4806fd](https://github.com/rjskene/pipeline/commit/b4806fd9e68d8eb1e72c0e3525bd7da17ff598b8))
* **plan-waves:** --stage=execute file-conflict extraction emits unnormalized paths and junk tokens, so real shared-file conflicts are missed ([b2229c8](https://github.com/rjskene/pipeline/commit/b2229c83fa7c4d069114ffe73d8916b7f3f089aa))
* **plan-waves:** make the Wave line verb reflect --stage ([#1230](https://github.com/rjskene/pipeline/issues/1230)) ([4915342](https://github.com/rjskene/pipeline/commit/4915342cb56699a7126bf8e7d746f868955ab405))
* **plan-waves:** normalize extracted paths and reject junk tokens ([#1230](https://github.com/rjskene/pipeline/issues/1230)) ([b817f7e](https://github.com/rjskene/pipeline/commit/b817f7e21e8eab1e5b7d8d18d72748029699cb35))
* **plan-waves:** select the plan comment by anchored heading, not substring ([8b38ab1](https://github.com/rjskene/pipeline/commit/8b38ab14f6224622d6857b761fb736c1a59a39bb))
* **plan-waves:** select the plan comment by anchored heading, not substring ([#1240](https://github.com/rjskene/pipeline/issues/1240)) ([64646c1](https://github.com/rjskene/pipeline/commit/64646c1ae4c0bdc12455af091a79f10726f7bedd))
* **scripts:** extract shared body-path helper, fix path-b normalization drift ([#1239](https://github.com/rjskene/pipeline/issues/1239)) ([a8c1422](https://github.com/rjskene/pipeline/commit/a8c1422c07b76633d75e30b0161931bd9545a078))
* **split-role-gate:** resolve the RED anchor against origin/&lt;base&gt;, not the stale local base ref ([4e57f53](https://github.com/rjskene/pipeline/commit/4e57f53e1191d073da0e67b43a666b266d5db8e6))
* **split-role-gate:** resolve the RED anchor against origin/&lt;base&gt;, not the stale local base ref ([ae812d8](https://github.com/rjskene/pipeline/commit/ae812d88e8c96d45fd43fc9726985ff9bcb240d5)), closes [#1237](https://github.com/rjskene/pipeline/issues/1237)
* **tests:** allow-list PIPELINE_TRUST_PROFILE in config-drift check ([80cde5e](https://github.com/rjskene/pipeline/commit/80cde5eb63e5800d87048a962fea4bc7fb28b2cc))
* **tests:** escape literal backticks in Case D so the else branch is reachable ([ff1d5f1](https://github.com/rjskene/pipeline/commit/ff1d5f1735ac9a7cf780be086393d83bdd3557aa)), closes [#1232](https://github.com/rjskene/pipeline/issues/1232)
* **tests:** scope test-high-uncertainty-match drift guard to tracked files ([6c6a021](https://github.com/rjskene/pipeline/commit/6c6a021f49812f9a0d2ad9b823b8ded6d3d39ac8)), closes [#1255](https://github.com/rjskene/pipeline/issues/1255)
* **tests:** scope test-path-c-args-directive-removed guard to tracked files ([f885715](https://github.com/rjskene/pipeline/commit/f885715da61fce688fc3800173b0974b633eb331)), closes [#1255](https://github.com/rjskene/pipeline/issues/1255)
* **tests:** test-path-c-args-directive-removed.sh greps gitignored paths and fails on any host with local artifacts ([1b40cc6](https://github.com/rjskene/pipeline/commit/1b40cc6bed4ff3029e1285e7367e1ab6a321f4e7))
* **tests:** unbalanced backticks in test-red-green-ledger-prose.sh Case D leave the D(0) failure branch dead ([c6cf149](https://github.com/rjskene/pipeline/commit/c6cf14918d638b6b57d9de461eafa792393eee29))
* **verify-execute-completion:** locale-pin the delta comm so pre-existing dirt is never a leak ([642c085](https://github.com/rjskene/pipeline/commit/642c0854d300606bd3af8020500134d139ec20e1))
* **verify-execute-completion:** recover-push wins over recover-label on stale remote ref ([2f2f477](https://github.com/rjskene/pipeline/commit/2f2f47799154f9ed58827921795095393db8fda3)), closes [#1258](https://github.com/rjskene/pipeline/issues/1258)
* **verify-execute-completion:** reject unrecognised --clean-main args ([e91c853](https://github.com/rjskene/pipeline/commit/e91c8534d40465d1a0b51ce54b29cdb9abedaf84))
* **verify-execute-completion:** reject unrecognised --clean-main args ([d843bc8](https://github.com/rjskene/pipeline/commit/d843bc82ab29d22de05496d9940d3f1220597908)), closes [#1266](https://github.com/rjskene/pipeline/issues/1266)
* **verify-execute-completion:** reports recover-label when the branch is committed-but-unpushed with no PR ([a0c39e7](https://github.com/rjskene/pipeline/commit/a0c39e73e6bf5e7a9be0ed3ae029f7a2e40394e9))
* **verify-execute-completion:** require an OPEN PR before trusting recover-label ([595d266](https://github.com/rjskene/pipeline/commit/595d26612000776b8752873b19438f693e8bd347))
* **verify-execute-completion:** require an OPEN PR before trusting recover-label ([dc7d6d0](https://github.com/rjskene/pipeline/commit/dc7d6d0d87e7f38e2da58475fb056eadd5061395)), closes [#1260](https://github.com/rjskene/pipeline/issues/1260)

## [0.23.24](https://github.com/rjskene/pipeline/compare/v0.23.23...v0.23.24) (2026-08-18)


### Features

* **doctor:** warn when PIPELINE_PROJECT_ROOT is unset ([#1215](https://github.com/rjskene/pipeline/issues/1215)) ([a34ed14](https://github.com/rjskene/pipeline/commit/a34ed14d42ded44db511846d0e4385270fa45303))
* **evaluate:** require executable verification + negative control for guard claims ([#1218](https://github.com/rjskene/pipeline/issues/1218)) ([12f946e](https://github.com/rjskene/pipeline/commit/12f946e6ede8bb2f57af7d175476efdc8c3351da))
* **evaluate:** require executable verification + negative control for guard claims ([#1218](https://github.com/rjskene/pipeline/issues/1218)) ([a7efb81](https://github.com/rjskene/pipeline/commit/a7efb8199ff365e046b0abe5f27ebe831f47e73d))
* **plan-eval:** add mechanical exact-match guard sweep ([#1200](https://github.com/rjskene/pipeline/issues/1200)) ([f29db2c](https://github.com/rjskene/pipeline/commit/f29db2c6d806b7d180f224e0186cb70e7dab8479))
* **plan-eval:** run exact-match guard sweep in Phase 1 ([#1200](https://github.com/rjskene/pipeline/issues/1200)) ([4fe2eb4](https://github.com/rjskene/pipeline/commit/4fe2eb4408be26748f6bb93059b448c4242fbef9))
* **run-test-suite:** add --chunk k/n foreground chunk mode ([#1208](https://github.com/rjskene/pipeline/issues/1208)) ([bc74807](https://github.com/rjskene/pipeline/commit/bc748076c1f60ec07c98fb2d41b5d252280d1436))
* **scripts:** add exact-match assertion guard sweep ([#1200](https://github.com/rjskene/pipeline/issues/1200)) ([f848325](https://github.com/rjskene/pipeline/commit/f848325d342f4901b7d2912566787eec7523474d))
* **split-role-gate:** thread PIPELINE_TEST_FILE_GLOBS from eval caller + config ([#1201](https://github.com/rjskene/pipeline/issues/1201)) ([9718841](https://github.com/rjskene/pipeline/commit/9718841bc6a95e38188c5004dfdfaa0bf7c7513d))


### Bug Fixes

* **campaign:** advance the base by fetch + --base, never by mutating the primary checkout ([#1214](https://github.com/rjskene/pipeline/issues/1214)) ([73488b3](https://github.com/rjskene/pipeline/commit/73488b3378346249a456ab237ebbef56f537b05f))
* **campaign:** advance the base by fetch + explicit --base, never by mutating the primary checkout ([4bd187e](https://github.com/rjskene/pipeline/commit/4bd187e853052b54d591fbb85fc78fc1f997a52b))
* **comment-trust:** make untrusted-opener refusal idempotent and terminal ([9924906](https://github.com/rjskene/pipeline/commit/9924906763d54e2f8491307015d76463cf652b70))
* **comment-trust:** make untrusted-opener refusal idempotent and terminal ([db5d39e](https://github.com/rjskene/pipeline/commit/db5d39eeae2614ac0b8466df43b0503e7ca25bd9))
* **drift-guard:** recover the base ref without moving HEAD or the checked-out branch ([#1214](https://github.com/rjskene/pipeline/issues/1214)) ([4582de4](https://github.com/rjskene/pipeline/commit/4582de4af183fa49ca32329a34313e49ac74a40e))
* evaluation fixes for [#1212](https://github.com/rjskene/pipeline/issues/1212) — exclude subshell/backtick delimiters from redirect target token ([da0098c](https://github.com/rjskene/pipeline/commit/da0098ca4003b0f59921a7e15acfa328fd4812bf))
* evaluation fixes for [#1216](https://github.com/rjskene/pipeline/issues/1216) — scope extract_section to the PATH D block ([6d7b539](https://github.com/rjskene/pipeline/commit/6d7b53993badb84a381cc763ea3ee04553ecf4a2))
* **execute-dispatch:** ban run_in_background test runs, orchestrator-owned recovery ([#1208](https://github.com/rjskene/pipeline/issues/1208)) ([89dd870](https://github.com/rjskene/pipeline/commit/89dd8706fa2dcf5b4eb8ca47cd8a82c48b365848))
* **execute-dispatch:** ban run_in_background test runs, orchestrator-owned recovery ([#1208](https://github.com/rjskene/pipeline/issues/1208)) ([18ff160](https://github.com/rjskene/pipeline/commit/18ff1607dfdb05c202500eb3a83f05febd81430e))
* **fullsend:** assign MAIN_REPO in Boot and guard unassigned skill vars ([#1215](https://github.com/rjskene/pipeline/issues/1215)) ([d4a9acc](https://github.com/rjskene/pipeline/commit/d4a9accb962a893dd939cdcf437133280d018c6d))
* **fullsend:** assign MAIN_REPO in Boot and guard unassigned skill vars ([#1215](https://github.com/rjskene/pipeline/issues/1215)) ([9ba205f](https://github.com/rjskene/pipeline/commit/9ba205fe41b4425ea25dac42bcf6c90971588f2d))
* **guards:** resolve PIPELINE_BASE_BRANCH from caller repo in cross-cutting aggregator ([af53241](https://github.com/rjskene/pipeline/commit/af532411878096ededc836240f1a86a098ad8f3f))
* **guards:** resolve PIPELINE_BASE_BRANCH from caller repo in cross-cutting aggregator ([a81cdce](https://github.com/rjskene/pipeline/commit/a81cdce400865f35d4de45351ed77787b8fac04b)), closes [#1217](https://github.com/rjskene/pipeline/issues/1217)
* **hooks:** restrict_paths redirect scan blocks every .claude/ target, not just protected control files ([dbe6dba](https://github.com/rjskene/pipeline/commit/dbe6dbab72d7042602e9a36b5f8c65b4cdd2487d))
* **hooks:** scope restrict_paths redirect-target scan to protected patterns ([#1212](https://github.com/rjskene/pipeline/issues/1212)) ([af07b7c](https://github.com/rjskene/pipeline/commit/af07b7c398d776654600657dc7cf9e1220c81920))
* **plan-issue:** make canonical Task N wording path-aware for PATH D ([59dceca](https://github.com/rjskene/pipeline/commit/59dceca3bb223a0dab4168c3b6a58026eb5fbd2e))
* **plan-issue:** make canonical Task N wording path-aware for PATH D ([d9d4a2e](https://github.com/rjskene/pipeline/commit/d9d4a2e5de15081a7ac5b66e472a53187d8dff27)), closes [#1216](https://github.com/rjskene/pipeline/issues/1216)
* **split-role-gate:** lock only discoverable test files, not test-root data fixtures ([#1201](https://github.com/rjskene/pipeline/issues/1201)) ([524118a](https://github.com/rjskene/pipeline/commit/524118a37f4568b74d3175328796b879c4387eb0))
* **split-role-gate:** narrow W7 lock scope to test files, not test-root fixtures ([#1201](https://github.com/rjskene/pipeline/issues/1201)) ([ba2e53a](https://github.com/rjskene/pipeline/commit/ba2e53a87ffad3dac39a22d8fcb712a1d5c9ba3c))
* **tests:** drop glob-style var mention tripping check-config-drift ([62d2f72](https://github.com/rjskene/pipeline/commit/62d2f728050dd45cf793223cc6a03bef9ae96f53)), closes [#1199](https://github.com/rjskene/pipeline/issues/1199)
* **tests:** narrow quick-fix collision-warning assertion to avoid systemd-run false positive ([4788ed4](https://github.com/rjskene/pipeline/commit/4788ed4e6d5dc6184f2389c96389977131667f14))
* **tests:** narrow quick-fix collision-warning assertion to avoid systemd-run false positive ([88c63d7](https://github.com/rjskene/pipeline/commit/88c63d7d6feef5f4f91a074472322d6ee2ef0560)), closes [#1206](https://github.com/rjskene/pipeline/issues/1206)
* **tests:** resolver test hermeticity misses PIPELINE_BASE_BRANCH scrub ([930e6cf](https://github.com/rjskene/pipeline/commit/930e6cfc51bb8c77df914c0226bee14776aaa3ee))
* **tests:** scrub PIPELINE_BASE_BRANCH in test-resolve-execute-dispatch hermeticity wrapper ([2c8ac0d](https://github.com/rjskene/pipeline/commit/2c8ac0d519067f009c76fba6e3e35b124837ea50)), closes [#1199](https://github.com/rjskene/pipeline/issues/1199)
* **tests:** scrub PIPELINE_BASE_BRANCH in test-resolve-stage-model hermeticity wrapper ([d0f0c5a](https://github.com/rjskene/pipeline/commit/d0f0c5a0e242e283d30b474543bb1a2a24b94b90)), closes [#1199](https://github.com/rjskene/pipeline/issues/1199)
* **tests:** scrub PIPELINE_LOGS_ENABLED in test-usage-gate hermeticity setup ([5eb2867](https://github.com/rjskene/pipeline/commit/5eb28676fa7a4659a18934379107adbd502cf87f)), closes [#1199](https://github.com/rjskene/pipeline/issues/1199)
* **verify-execute-completion:** emit CLEAN=untracked-only instead of dirty ([e08e856](https://github.com/rjskene/pipeline/commit/e08e85652bc2dab7c727923d821e3d82c3b49e8a)), closes [#1207](https://github.com/rjskene/pipeline/issues/1207)
* **verify-execute-completion:** emit CLEAN=untracked-only so --clean-main stops flagging untracked-only checkouts as dirty ([da20e5f](https://github.com/rjskene/pipeline/commit/da20e5f48db465a233454d8dfc643bb32921c832))
* **worktree:** actuate explicit --base from origin tip, never mutate the checked-out branch ([#1214](https://github.com/rjskene/pipeline/issues/1214)) ([48e9547](https://github.com/rjskene/pipeline/commit/48e9547b6069ca0b0cbba310cbf9cf5ee761b5c6))

## [0.23.23](https://github.com/rjskene/pipeline/compare/v0.23.22...v0.23.23) (2026-08-03)


### Features

* **model-routing:** add resolve-stage-model.sh single-source stage-model resolver ([#1186](https://github.com/rjskene/pipeline/issues/1186)) ([a96de93](https://github.com/rjskene/pipeline/commit/a96de933b0652d7a03c0e206ed08bbb065cdd528))
* **model-routing:** execute resolver emits named models only; accept PATH A/C ([#1186](https://github.com/rjskene/pipeline/issues/1186)) ([d61e9f0](https://github.com/rjskene/pipeline/commit/d61e9f002b763f01b96307062a20a6c92797dee9))
* **model-routing:** explicit per-stage model pins; retire `inherit` at dispatch sites ([#1186](https://github.com/rjskene/pipeline/issues/1186)) ([074c930](https://github.com/rjskene/pipeline/commit/074c9303bea503f5d66534105a27a95c496431b5))
* **model-routing:** pin stage models at every dispatch read-site; retire inherit prose ([#1186](https://github.com/rjskene/pipeline/issues/1186)) ([8c36dd1](https://github.com/rjskene/pipeline/commit/8c36dd156c186e4bef9409f1854fe69c0823a4c9))
* **model-routing:** verify-dispatch accepts PATH A/C dispatch specs ([#1186](https://github.com/rjskene/pipeline/issues/1186)) ([8edaa65](https://github.com/rjskene/pipeline/commit/8edaa65dd5ec508c59fb7ec49948821300419a78))
* **tokenomics:** bake Fable 5 list-price defaults + config anchors ([#1186](https://github.com/rjskene/pipeline/issues/1186)) ([a237a37](https://github.com/rjskene/pipeline/commit/a237a374c666426b028f0c7b3a37d55f820447da))


### Bug Fixes

* **hooks:** mask ANSI-C quoted regions in the cd command-position scan ([92e1837](https://github.com/rjskene/pipeline/commit/92e1837ee5d0ac5fcc6194e0efbf2d71f972e0c7)), closes [#1192](https://github.com/rjskene/pipeline/issues/1192)
* **hooks:** mask quoted regions before the cd command-position scan ([#1190](https://github.com/rjskene/pipeline/issues/1190)) ([6be0a30](https://github.com/rjskene/pipeline/commit/6be0a309733cf757096d632e8e908af762c8337b))
* **hooks:** mask quoted regions before the cd command-position scan ([#1190](https://github.com/rjskene/pipeline/issues/1190)) ([d6245ad](https://github.com/rjskene/pipeline/commit/d6245ad0592be3ef9c68216e1e8dd6985ab24902))
* **hooks:** resolve a wrapper's option/positional argument before the interpreter word ([#1194](https://github.com/rjskene/pipeline/issues/1194)) ([479c893](https://github.com/rjskene/pipeline/commit/479c8938508718e38b0c25c0cec1207d888e151e))
* **hooks:** resolve leading cd target against the project boundary ([c5f7653](https://github.com/rjskene/pipeline/commit/c5f765349d697efedfc6f527fc1b3ef6e0bd7f9b))
* **hooks:** resolve leading cd target against the project boundary ([#1188](https://github.com/rjskene/pipeline/issues/1188)) ([a5bd7a1](https://github.com/rjskene/pipeline/commit/a5bd7a142daece2e82a443d5e09db4538d8fc2b4))
* **hooks:** reword a comment to stop tripping the slash-command namespace guard ([1773ea5](https://github.com/rjskene/pipeline/commit/1773ea59e342ced44fdfb3e889becfd8c09e2cf1)), closes [#1192](https://github.com/rjskene/pipeline/issues/1192)
* **hooks:** scan nested shell -c strings and mask heredoc/ANSI-C regions ([#1192](https://github.com/rjskene/pipeline/issues/1192)) ([3363685](https://github.com/rjskene/pipeline/commit/33636856f9b2cea6e92c5c5523d3eaf468fe5335))
* **hooks:** scan one level into a nested shell -c string for cd escapes ([3b5e8bc](https://github.com/rjskene/pipeline/commit/3b5e8bc4b951a50a16cb215472565867c3254b6d)), closes [#1192](https://github.com/rjskene/pipeline/issues/1192)
* **hooks:** stop reading an arithmetic left-shift as a heredoc operator ([#1194](https://github.com/rjskene/pipeline/issues/1194)) ([e4d8f27](https://github.com/rjskene/pipeline/commit/e4d8f27738e409003c57b42c843a98dc8ca0213f))
* **hooks:** treat a bare -- as end-of-options in the nested-shell recognizer ([#1194](https://github.com/rjskene/pipeline/issues/1194)) ([119cd38](https://github.com/rjskene/pipeline/commit/119cd38b15caadeff30f74dc0c67b919acb92ef7))
* **hooks:** treat heredoc bodies as data in the cd and protected-write scans ([7319ef9](https://github.com/rjskene/pipeline/commit/7319ef9450b2b2673a58ce519d3a9bc857ca78ae)), closes [#1192](https://github.com/rjskene/pipeline/issues/1192)
* **hooks:** wrapper arity + interpreter guard, arithmetic &lt;&lt; masking, POSIX -- ([#1194](https://github.com/rjskene/pipeline/issues/1194)) ([966717a](https://github.com/rjskene/pipeline/commit/966717abf8d518c0e4d891793fce127b14acaf0e))
* **split-role-gate:** scope locked-tests via PIPELINE_TEST_ROOTS ([#1182](https://github.com/rjskene/pipeline/issues/1182)) ([ac8d46c](https://github.com/rjskene/pipeline/commit/ac8d46cfbc89004523486ededc6d43827ed10623))
* **split-role-gate:** scope locked-tests via PIPELINE_TEST_ROOTS ([#1182](https://github.com/rjskene/pipeline/issues/1182)) ([6f85f40](https://github.com/rjskene/pipeline/commit/6f85f4045a3de7104f3156ac792f011c07c3cb31))

## [0.23.22](https://github.com/rjskene/pipeline/compare/v0.23.21...v0.23.22) (2026-07-13)


### Bug Fixes

* **evaluate-issue-pr:** treat None/N/A shared-tests sentinel as empty allow-list ([4d308fb](https://github.com/rjskene/pipeline/commit/4d308fb5f2de97dfd201da1d4f97d7e9c6d357a6))
* **evaluate-issue-pr:** treat None/N/A shared-tests sentinel as empty allow-list ([5a9ba73](https://github.com/rjskene/pipeline/commit/5a9ba73ab3869c2fb42050285031ba965611ce0f))

## [0.23.21](https://github.com/rjskene/pipeline/compare/v0.23.20...v0.23.21) (2026-07-12)


### Features

* **status:** add an UNMERGED PRs ledger table to /pipeline:status (full open-PR view) ([7e5a5d2](https://github.com/rjskene/pipeline/commit/7e5a5d2f871581ecc3efb722aa46ae0a0276d63c))
* **status:** UNMERGED PRs advisory ledger (list-open-prs.sh + renderer section) ([#1168](https://github.com/rjskene/pipeline/issues/1168)) ([e1645a8](https://github.com/rjskene/pipeline/commit/e1645a8bb9040d5816ca9ff3d0e4606907d27f06))
* **visualize:** add /pipeline:visualize — document/diff → self-contained HTML (local render) ([05593de](https://github.com/rjskene/pipeline/commit/05593de4f119c7eedab6b1a91213c4bf4bec1a74))
* **visualize:** add /pipeline:visualize skill — document/diff → self-contained HTML ([0b7a195](https://github.com/rjskene/pipeline/commit/0b7a195557365e82106a6d512d743e60a539503f)), closes [#1174](https://github.com/rjskene/pipeline/issues/1174)


### Bug Fixes

* **analyze-issues:** strip CR at .scope/.body jq boundaries for Windows CRLF jq ([#1165](https://github.com/rjskene/pipeline/issues/1165)) ([8ef5579](https://github.com/rjskene/pipeline/commit/8ef557980a595af57aaefcfa0a866d1a084b1a16))
* **analyze-issues:** strip CR at .scope/.body jq boundaries for Windows CRLF jq ([#1165](https://github.com/rjskene/pipeline/issues/1165)) ([a1173f5](https://github.com/rjskene/pipeline/commit/a1173f5d036aecfca2feb70a73b0a2c8b4997fde))
* **parse-tracker-children:** accept punctuation-decorated Rollout-sequence heading ([#1164](https://github.com/rjskene/pipeline/issues/1164)) ([834e479](https://github.com/rjskene/pipeline/commit/834e47951d068886c660ab5780a16b7adc4d2a54))
* **review:** anchor body closing-keyword scan with word boundary ([#1168](https://github.com/rjskene/pipeline/issues/1168)) ([b429738](https://github.com/rjskene/pipeline/commit/b429738ba6da8d355cbf40d434a72d64eda2b704))
* **status:** parse-tracker-children default mode drops children when Rollout-sequence heading has trailing text ([8a18bef](https://github.com/rjskene/pipeline/commit/8a18bef3c95119e22328ca81a5b8800887074c91))

## [0.23.20](https://github.com/rjskene/pipeline/compare/v0.23.19...v0.23.20) (2026-07-10)


### Bug Fixes

* **analyze-issues:** strip CR on jq -r .number reads so Windows CRLF jq no longer breaks child-index lookup and body-reference tracker fits ([#1158](https://github.com/rjskene/pipeline/issues/1158)) ([34440bf](https://github.com/rjskene/pipeline/commit/34440bf4f56afcb511441e510a9458a1f5e6b1ac))
* **audit-compliance:** strip CR on jq -r file-path reads so Windows CRLF jq no longer zeroes SRC_COUNT/indices and misjudges the TDD verdict ([#1158](https://github.com/rjskene/pipeline/issues/1158)) ([f91bfc5](https://github.com/rjskene/pipeline/commit/f91bfc5f451ce49126b9ab6b83484bdd038d4cd2))
* **auto-close-trackers:** merged PR child reports MERGED not CLOSED — tracker never auto-closes ([a6c5d8f](https://github.com/rjskene/pipeline/commit/a6c5d8f716bc2d80d377ed9cf052ff5985615256))
* **auto-close-trackers:** treat merged PR child as done alongside CLOSED ([bfdf17d](https://github.com/rjskene/pipeline/commit/bfdf17d0672c0df9f89f5606502d26f39e99147e)), closes [#1156](https://github.com/rjskene/pipeline/issues/1156)
* **auto-merge-gate:** strip CR on jq -r mergeable/mergeStateStatus so Windows CRLF jq no longer blocks every green PR ([#1158](https://github.com/rjskene/pipeline/issues/1158)) ([82f5727](https://github.com/rjskene/pipeline/commit/82f572730421084a38f9e4215838acd22737f763))
* **auto-merge:** make the greenlight base check next-branch aware ([2eeb160](https://github.com/rjskene/pipeline/commit/2eeb1605344b42f83446b72ca6393bff7d600538))
* **auto-merge:** make the greenlight base check next-branch aware ([f64e276](https://github.com/rjskene/pipeline/commit/f64e276f4e6e5c9165e178da98905680349b3bdb)), closes [#1148](https://github.com/rjskene/pipeline/issues/1148)
* **cost-latency-report:** route jq through a CR-stripping wrapper so Windows CRLF jq no longer misprices/miscounts records (unpriced leak, model lookup miss) ([#1158](https://github.com/rjskene/pipeline/issues/1158)) ([6309bf1](https://github.com/rjskene/pipeline/commit/6309bf108ff9e9a1fc35a373fddd42537c414df3))
* **doctor-on-update:** guard version downgrades/flip-flops with a sort -V monotonicity gate ([3e9cdc9](https://github.com/rjskene/pipeline/commit/3e9cdc9009280d58def50e20239add6ba19b6f66))
* **doctor-on-update:** guard version downgrades/flip-flops with a sort -V monotonicity gate ([9f539f3](https://github.com/rjskene/pipeline/commit/9f539f34444bf0d13e327963b786ac0a7f462ac4)), closes [#1152](https://github.com/rjskene/pipeline/issues/1152)
* **doctor:** strip CR on jq -r hook-command reads so Windows CRLF jq no longer falsely reports "no pipeline hook entries" in settings_residual ([#1158](https://github.com/rjskene/pipeline/issues/1158)) ([05dd52d](https://github.com/rjskene/pipeline/commit/05dd52d016d9e07e1bd4bac5dff05cbedc4e7660))
* **doctor:** trim next label description under GitHub 100-char max ([197f3ff](https://github.com/rjskene/pipeline/commit/197f3ffdf1575a34400ba3766c2b7b1a06baee8d))
* **doctor:** trim next label description under GitHub 100-char max ([c801758](https://github.com/rjskene/pipeline/commit/c801758c3e2121a2e6286fe0195540941c2b9731)), closes [#1147](https://github.com/rjskene/pipeline/issues/1147)
* **hooks:** resolve Windows/MSYS restrict_paths over-block ([d24c0e7](https://github.com/rjskene/pipeline/commit/d24c0e708c132b66a721178f44e94fae89f26108))
* **hooks:** resolve Windows/MSYS restrict_paths over-block ([#1153](https://github.com/rjskene/pipeline/issues/1153)) ([91c8a28](https://github.com/rjskene/pipeline/commit/91c8a28b5fd58616b37ee1efd327a50337d5510d))
* **migrate-from-subtree:** strip CR on jq -r hook-command read so Windows CRLF jq no longer skips residual hook removal under --patch settings ([#1158](https://github.com/rjskene/pipeline/issues/1158)) ([0afeaba](https://github.com/rjskene/pipeline/commit/0afeaba581dae250fa5ca3913ffaa23b59f7b3db))
* **parse-tracker-children:** accept decorated '## Rollout sequence (…)' heading ([2c1ea28](https://github.com/rjskene/pipeline/commit/2c1ea2827e4dde84beefd70f9070ad2a272dbfb2)), closes [#1157](https://github.com/rjskene/pipeline/issues/1157)
* **parse-tracker-children:** exact heading anchor rejects decorated '## Rollout sequence (…)' — tracker parses zero children ([17a676e](https://github.com/rjskene/pipeline/commit/17a676e7284152081a9119c17eb6320a52e0a53f))
* **render-status-table:** strip CR at jq-&gt;shell boundaries so Windows CRLF jq no longer collapses every tracker to "all children closed" ([#1158](https://github.com/rjskene/pipeline/issues/1158)) ([ca8c916](https://github.com/rjskene/pipeline/commit/ca8c9164e853f663529679c223f43f5bb78e0ac0))
* **reports/rewrite-eval:** strip CR on live-gh jq reads (Windows CRLF, same class as [#1158](https://github.com/rjskene/pipeline/issues/1158)) ([04dde63](https://github.com/rjskene/pipeline/commit/04dde6369686ba9ee4db12abe3d5959760edc422))
* **reports/rewrite-eval:** strip CR on live-gh jq reads (Windows CRLF) ([41d7aa4](https://github.com/rjskene/pipeline/commit/41d7aa444ec28b22897382b6c02dd6111e25b3e4))
* **reports:** strip CR on jq -r number-list dry-run loops (Windows CRLF cosmetic sweep) ([#1158](https://github.com/rjskene/pipeline/issues/1158)) ([6bfcde9](https://github.com/rjskene/pipeline/commit/6bfcde9c7cc8346c05f52194735b124623ad498b))
* **scripts:** strip CR at jq-&gt;shell boundaries — Windows CRLF jq hardening ([#1158](https://github.com/rjskene/pipeline/issues/1158)) ([f2100cb](https://github.com/rjskene/pipeline/commit/f2100cbb240f7cdef1612d70cc305f582bd37387))

## [0.23.19](https://github.com/rjskene/pipeline/compare/v0.23.18...v0.23.19) (2026-06-30)


### Features

* **verify:** add check-cross-cutting-guards.sh aggregator ([#1132](https://github.com/rjskene/pipeline/issues/1132)) ([bd8ca26](https://github.com/rjskene/pipeline/commit/bd8ca26332f60a45924071cce2dbf8f8d3e3e33a))
* **verify:** cross-cutting-guards lint aggregator + pre-PR/eval wiring ([#1132](https://github.com/rjskene/pipeline/issues/1132)) ([4340cff](https://github.com/rjskene/pipeline/commit/4340cff4b79b7d6309b5cebc41fdce2d7c4299d3))
* **verify:** run cross-cutting guards pre-PR in execute-issue-plan ([#1132](https://github.com/rjskene/pipeline/issues/1132)) ([4b8ecfb](https://github.com/rjskene/pipeline/commit/4b8ecfb8a9346e32755b13c4dd47dcb1778f4882))
* **verify:** wire cross-cutting guards into pr-eval + fullsend dispatch ([#1132](https://github.com/rjskene/pipeline/issues/1132)) ([d530f6a](https://github.com/rjskene/pipeline/commit/d530f6af3594282aa37daa99f06f1a23e3792fb2))


### Bug Fixes

* **hooks:** admit in-repo .venv-host/Scripts paths in restrict_paths boundary check ([7086334](https://github.com/rjskene/pipeline/commit/70863342184231baf7510e0c620ecb3b9620e42d))
* **hooks:** admit in-repo .venv-host/Scripts paths in restrict_paths boundary check [#1135](https://github.com/rjskene/pipeline/issues/1135) ([ebecfd0](https://github.com/rjskene/pipeline/commit/ebecfd08eaa3539a5354aee5dad91460b2b3d440))
* **hooks:** block dest-via-flag + interpreter-inline writes in restrict_paths ([003f99d](https://github.com/rjskene/pipeline/commit/003f99d1380c9065200e452a7a940179f37e2752))
* **hooks:** block dest-via-flag + interpreter-inline writes in restrict_paths ([ce86275](https://github.com/rjskene/pipeline/commit/ce8627566bdf2ebde15a2c78f14c4706fa8ed0cf)), closes [#1138](https://github.com/rjskene/pipeline/issues/1138)
* **hooks:** block no-space glued -t&lt;protected&gt; dest in restrict_paths emit path [#1138](https://github.com/rjskene/pipeline/issues/1138) ([88f3e90](https://github.com/rjskene/pipeline/commit/88f3e905a67af911828faedf1da133da5ec31fdc))

## [0.23.18](https://github.com/rjskene/pipeline/compare/v0.23.17...v0.23.18) (2026-06-29)


### Bug Fixes

* **hooks:** gate protected-file guard on writes, anchor relative paths on project root ([b31abf4](https://github.com/rjskene/pipeline/commit/b31abf4bb134fa1ef804318bcae2e77a03ab1497))
* **hooks:** resolve relative paths on project root and gate protected guard on writes ([#1136](https://github.com/rjskene/pipeline/issues/1136)) ([aeb9e34](https://github.com/rjskene/pipeline/commit/aeb9e34168c92ff26782cd33db572adc0085abf9))

## [0.23.17](https://github.com/rjskene/pipeline/compare/v0.23.16...v0.23.17) (2026-06-29)


### Features

* **base-routing:** actuate next routing in skills + docs ([f6af8b5](https://github.com/rjskene/pipeline/commit/f6af8b5d497723d42c9d621a7c6ba1d2e1fa78f4))
* **base-routing:** actuate the next label onto a configurable next-branch ([d1859f2](https://github.com/rjskene/pipeline/commit/d1859f2adedd3c742670d7f0919f4f88b3e6ee50))
* **base-routing:** doctor next-branch knob/actuation ([29063de](https://github.com/rjskene/pipeline/commit/29063de9edcd010a6d7bc78a68ba2521819ae598))
* **base-routing:** init emits commented PIPELINE_NEXT_* knobs ([2409422](https://github.com/rjskene/pipeline/commit/240942254ce65f68e2821f81ce6a7056cbe951d9))
* **base-routing:** render-status-table next-branch knob/actuation ([3519581](https://github.com/rjskene/pipeline/commit/3519581dce0dc7620c5483267eb8d622bc33cdda))
* **base-routing:** seed PIPELINE_NEXT_* knobs in config template ([d94c918](https://github.com/rjskene/pipeline/commit/d94c918ddc53302703dbd09610ffa63b5f7faf37)), closes [#1128](https://github.com/rjskene/pipeline/issues/1128)
* **base-routing:** setup-worktree --base actuation for next-branch ([08ff9ca](https://github.com/rjskene/pipeline/commit/08ff9ca5ea00d8c589410d48153dac01fd630e78))


### Bug Fixes

* **cost-latency:** bulk-jq capture validation + single-pass pricing to fix parallel-load timeout ([9ea107e](https://github.com/rjskene/pipeline/commit/9ea107e49682991f524ed2d2678f845eab2954e0)), closes [#1125](https://github.com/rjskene/pipeline/issues/1125)
* **cost-latency:** bulk-jq capture validation to fix parallel-load timeout ([b56a56e](https://github.com/rjskene/pipeline/commit/b56a56ecbc8750c279f961823bdd8838ecd87926))

## [0.23.16](https://github.com/rjskene/pipeline/compare/v0.23.15...v0.23.16) (2026-06-22)


### Bug Fixes

* **evaluate-issue-pr:** strip trailing reason from shared-tests parser paths ([#1121](https://github.com/rjskene/pipeline/issues/1121)) ([57c698b](https://github.com/rjskene/pipeline/commit/57c698be6e486e6c4375bd4d14440012d8dc00ba))
* **execute:** worktree-index staging precondition + --clean-main guard ([#1122](https://github.com/rjskene/pipeline/issues/1122)) ([f66b9b6](https://github.com/rjskene/pipeline/commit/f66b9b662fd56a640924c1b7edbd8b8ca7bec932))
* **execute:** worktree-index staging precondition + --clean-main guard ([#1122](https://github.com/rjskene/pipeline/issues/1122)) ([87d9ad0](https://github.com/rjskene/pipeline/commit/87d9ad0b04d32f1985217a3d22a26c19744e820e))
* **split-role-gate:** allow only red-authored self-edits to locked tests by commit+file origin ([#1121](https://github.com/rjskene/pipeline/issues/1121)) ([677076e](https://github.com/rjskene/pipeline/commit/677076e963b0eebf4d811b9ac910cd7f595ca043))
* **split-role-gate:** two false-positive block-split-role cases (multi-commit RED; plan-authorized green test edit) ([ad49a62](https://github.com/rjskene/pipeline/commit/ad49a627d349a61234f5315abf060a8ade396692))

## [0.23.15](https://github.com/rjskene/pipeline/compare/v0.23.14...v0.23.15) (2026-06-22)


### Features

* **guard:** add base-ref drift safety-net script ([#1106](https://github.com/rjskene/pipeline/issues/1106)) ([2b2ffaf](https://github.com/rjskene/pipeline/commit/2b2ffafdf98fa60db8701fc295fb05ab5bca569b))
* **observability:** attribute split-role RED/GREEN cost records ([#1098](https://github.com/rjskene/pipeline/issues/1098)) ([8e207ec](https://github.com/rjskene/pipeline/commit/8e207ec3acdf41e3d95cdf7583840c0f8de8ac40))
* **observability:** render split-role red/green cost split under --tokenomics ([68424e4](https://github.com/rjskene/pipeline/commit/68424e48c0bfd0950bbbacad3164a004548fc668))
* **observability:** tag split-role role + opus-red model on retroactive cost records ([982db61](https://github.com/rjskene/pipeline/commit/982db6100e88b3cae4418d08313075a7aef3a07b))
* **observability:** tag split-role role on forward cost-capture hook ([d727931](https://github.com/rjskene/pipeline/commit/d7279319c7a44a82beee9a6c434d1d0b3b9f1307))


### Bug Fixes

* **evaluate-issue-pr:** capture header-inline shared-tests path in Step 11.2b parser ([#1107](https://github.com/rjskene/pipeline/issues/1107)) ([2f068b2](https://github.com/rjskene/pipeline/commit/2f068b28de7483377936b19f9c2f455462ea7fc5))
* **evaluate-issue-pr:** capture header-inline shared-tests path in Step 11.2b parser ([#1107](https://github.com/rjskene/pipeline/issues/1107)) ([cecf6af](https://github.com/rjskene/pipeline/commit/cecf6afb5545e0edbe9c13e412a4431d43a2a0e0))
* **execute:** wire check-config-drift.sh as a pre-PR guard so undocumented PIPELINE_* drift is caught at execute-time, not CI ([d4dcf32](https://github.com/rjskene/pipeline/commit/d4dcf32d185521a773512a67bf348fe3841adb6e))
* **execute:** wire check-config-drift.sh as pre-PR guard in Step 9 ([#1102](https://github.com/rjskene/pipeline/issues/1102)) ([ae44237](https://github.com/rjskene/pipeline/commit/ae442377d9881f0f4fbec88990c35cb3df040b3a))
* **split-role:** guard against base-ref drift during execute dispatch ([#1106](https://github.com/rjskene/pipeline/issues/1106)) ([c0de4a8](https://github.com/rjskene/pipeline/commit/c0de4a8b5c1a18b5b486c8b924d5c568e084e59b))
* **split-role:** require green role to run the full suite before opening the PR ([#1108](https://github.com/rjskene/pipeline/issues/1108)) ([225c712](https://github.com/rjskene/pipeline/commit/225c71279da3fcea3a681a3fc76a670dfa517e04))
* **split-role:** require green role to run the full suite before opening the PR ([#1108](https://github.com/rjskene/pipeline/issues/1108)) ([7175781](https://github.com/rjskene/pipeline/commit/7175781ceb35085f0951ce0dbaecd639458cd4e9))
* **tests:** convert test-ci-fix-loop assertions to here-strings to kill SIGPIPE flake ([#1112](https://github.com/rjskene/pipeline/issues/1112)) ([23e5dd7](https://github.com/rjskene/pipeline/commit/23e5dd75a02bd10a0158fa519f558d5bef82c5b2))
* **tests:** convert test-ci-fix-loop assertions to here-strings to kill SIGPIPE flake ([#1112](https://github.com/rjskene/pipeline/issues/1112)) ([037533a](https://github.com/rjskene/pipeline/commit/037533a329fa707539e430ccc4ffd8799a1315ca))
* **tests:** drop unnecessary git commit from reap-test sandbox (CI lacks git identity) ([#1114](https://github.com/rjskene/pipeline/issues/1114)) ([bb34362](https://github.com/rjskene/pipeline/commit/bb343629dcadefbdc5a2af496b3877dd9d988f36))
* **tests:** sandbox reap-stale-visual-proof-servers test so it cannot touch live worktrees ([#1114](https://github.com/rjskene/pipeline/issues/1114)) ([10eaca6](https://github.com/rjskene/pipeline/commit/10eaca650f084e1fa9b393556a805052f93fff28))
* **tests:** sandbox reap-stale-visual-proof-servers test so it cannot touch live worktrees ([#1114](https://github.com/rjskene/pipeline/issues/1114)) ([9551522](https://github.com/rjskene/pipeline/commit/9551522e4e7fcf6243baf51ad1edac8c68eea7f8))
* **tokenomics:** pass capture JSON via temp files to avoid ARG_MAX in --emit-day-json ([#1099](https://github.com/rjskene/pipeline/issues/1099)) ([c480c4b](https://github.com/rjskene/pipeline/commit/c480c4b36158f169890bcb83ec1ac2b2c3cfa30f))
* **tokenomics:** pass capture JSON via temp files to avoid ARG_MAX in --emit-day-json ([#1099](https://github.com/rjskene/pipeline/issues/1099)) ([e3b9124](https://github.com/rjskene/pipeline/commit/e3b91244977707740cfb666172cb827613ef950f))

## [0.23.14](https://github.com/rjskene/pipeline/compare/v0.23.13...v0.23.14) (2026-06-21)


### Features

* add arm-usage-resume-cron spec-emitter for [#969](https://github.com/rjskene/pipeline/issues/969) resume contract ([#1041](https://github.com/rjskene/pipeline/issues/1041)) ([6fffdce](https://github.com/rjskene/pipeline/commit/6fffdce9bee74d2fcb028ec01679e03ec374b8b1))
* **split-role:** exempt plan-sanctioned shared test files from W7 lock ([#1089](https://github.com/rjskene/pipeline/issues/1089)) ([f9adad6](https://github.com/rjskene/pipeline/commit/f9adad65b39bffba32bc0c03458077c1df39570e))
* **split-role:** exempt plan-sanctioned shared test files from W7 lock ([#1089](https://github.com/rjskene/pipeline/issues/1089)) ([3bd3431](https://github.com/rjskene/pipeline/commit/3bd3431652a2ba4e39bd18589f3305e3967bb3a1))


### Bug Fixes

* **doctor:** defaults-in-code / overrides-only for --fix config ([#1052](https://github.com/rjskene/pipeline/issues/1052)) ([6994949](https://github.com/rjskene/pipeline/commit/699494910a5d7624b4361dc77867c98654eded32))
* **doctor:** stop --fix config seeding defaulted knobs; comment 5 in example ([#1052](https://github.com/rjskene/pipeline/issues/1052)) ([2ca893d](https://github.com/rjskene/pipeline/commit/2ca893d9105ad9361c210e9bfffeadcdb95c48c9))
* evaluation fixes for [#1089](https://github.com/rjskene/pipeline/issues/1089) — allowlist PIPELINE_SPLIT_ROLE_SHARED_TESTS (config-drift) ([bfd56b7](https://github.com/rjskene/pipeline/commit/bfd56b7e8199341141477c6b2cbe8ce8169a2a22))
* evaluation fixes for [#1093](https://github.com/rjskene/pipeline/issues/1093) — align line-455 green clause to 'approved-plan task' token ([f1d7613](https://github.com/rjskene/pipeline/commit/f1d76138ccec1c0a09817be59737e92394f7c2af))
* **fullsend:** drive two-phase split-role dispatch for inline PATH B execute ([#1093](https://github.com/rjskene/pipeline/issues/1093)) ([87584f6](https://github.com/rjskene/pipeline/commit/87584f63e4b32027be2bbb7d1f12bb41effbae40))
* **fullsend:** drive two-phase split-role dispatch for inline PATH B execute ([#1093](https://github.com/rjskene/pipeline/issues/1093)) ([3f3f71d](https://github.com/rjskene/pipeline/commit/3f3f71d9fbfbb0010e94883a8a2d2da1fbcb808f))
* **hooks:** deny per-worktree .git hooks/ in _worktree_pointer_allows ([#1070](https://github.com/rjskene/pipeline/issues/1070)) ([4243c5f](https://github.com/rjskene/pipeline/commit/4243c5fcee6b0e4ed248472adb50fbb0a5f6ad39))
* **hooks:** deny per-worktree .git hooks/ in _worktree_pointer_allows ([#1070](https://github.com/rjskene/pipeline/issues/1070)) ([6e7d409](https://github.com/rjskene/pipeline/commit/6e7d4096323cc979b961df2b74689318b23ae11d))

## [0.23.13](https://github.com/rjskene/pipeline/compare/v0.23.12...v0.23.13) (2026-06-19)


### Bug Fixes

* **model-routing:** infer split-role shape from [split-role-red] git anchor for inline dispatch ([#1077](https://github.com/rjskene/pipeline/issues/1077)) ([b107345](https://github.com/rjskene/pipeline/commit/b107345db1b91fdb1371939b8e99832eb42bf8e1))
* **model-routing:** infer split-role shape from [split-role-red] git anchor for inline dispatch ([#1077](https://github.com/rjskene/pipeline/issues/1077)) ([e4effd4](https://github.com/rjskene/pipeline/commit/e4effd4f20f8754b8bb53e7f29d9395858f7f537))
* **split-role-gate:** resolve earliest [split-role-red] anchor + allow purely-additive locked-file edits ([#1084](https://github.com/rjskene/pipeline/issues/1084)) ([81f571a](https://github.com/rjskene/pipeline/commit/81f571a3d54a73419a7242cdb409062ca273b56f))
* **split-role-gate:** resolve earliest [split-role-red] anchor + allow purely-additive locked-file edits ([#1084](https://github.com/rjskene/pipeline/issues/1084)) ([fedd9c1](https://github.com/rjskene/pipeline/commit/fedd9c1f3ec9954cfe9c123b2e18435f964692d4))


### Performance Improvements

* **split-role-gate:** trust green CI rollup to skip redundant suite-green re-run ([#1078](https://github.com/rjskene/pipeline/issues/1078)) ([948897d](https://github.com/rjskene/pipeline/commit/948897d40a8c7b0810b242ed409e15d96e71d78b))
* **split-role-gate:** trust green CI rollup to skip redundant suite-green re-run ([#1078](https://github.com/rjskene/pipeline/issues/1078)) ([140d91f](https://github.com/rjskene/pipeline/commit/140d91f3c84c2122a02cbfab3936a3f0e25682b3))

## [0.23.12](https://github.com/rjskene/pipeline/compare/v0.23.11...v0.23.12) (2026-06-18)


### Features

* **config:** default PIPELINE_PATH_B_SPLIT_ROLE to true (opt-OUT) ([#1057](https://github.com/rjskene/pipeline/issues/1057)) ([f9868dc](https://github.com/rjskene/pipeline/commit/f9868dc8084105b5760b1339b0e335851540e88b))
* **config:** default PIPELINE_PATH_B_SPLIT_ROLE to true (opt-OUT) ([#1057](https://github.com/rjskene/pipeline/issues/1057)) ([b5f8220](https://github.com/rjskene/pipeline/commit/b5f82204e5751345d6c32567eafbf633cfe18b74))
* **scripts:** add resolve-execute-dispatch single-source dispatch resolver ([#1056](https://github.com/rjskene/pipeline/issues/1056)) ([b15c1d4](https://github.com/rjskene/pipeline/commit/b15c1d49107e721bd46ca286ba25e586c6802769))
* **scripts:** post-hoc model+shape verify in verify-execute-completion ([#1056](https://github.com/rjskene/pipeline/issues/1056)) ([a024a5c](https://github.com/rjskene/pipeline/commit/a024a5c8adb1376213748e9d991cfb63cb832b0f))


### Bug Fixes

* **eval:** flag plan tasks whose named artifact path produced no tracked file ([#1065](https://github.com/rjskene/pipeline/issues/1065)) ([0f13f78](https://github.com/rjskene/pipeline/commit/0f13f7835d44aeaf1f4ffcfde2beee8c1665ec18))
* **fullsend:** keep unset=&gt;default-sonnet + pr-eval-never-gated wording in Step 6 routing block ([#1056](https://github.com/rjskene/pipeline/issues/1056)) ([c3935eb](https://github.com/rjskene/pipeline/commit/c3935eb62664766819cc25f64a9e76e33424b7db))
* **fullsend:** route Step 6 inline execute dispatch through resolve-execute-dispatch ([#1056](https://github.com/rjskene/pipeline/issues/1056)) ([f53c032](https://github.com/rjskene/pipeline/commit/f53c0328ca7cc0f8fe15a2d045209bd259adf3d0))
* **fullsend:** single-source inline execute dispatch resolver ([#1056](https://github.com/rjskene/pipeline/issues/1056)) ([0d4f01e](https://github.com/rjskene/pipeline/commit/0d4f01eb94dcb4378f70294f8ffcf8f0831a4188))
* **hooks:** exempt in-worktree edits of protected hooks dir under nested layout ([#1058](https://github.com/rjskene/pipeline/issues/1058)) ([e9e12f7](https://github.com/rjskene/pipeline/commit/e9e12f70f47dd215d2cceaa1b432bbb22320e5c4))
* **hooks:** exempt in-worktree edits of protected hooks dir under nested layout ([#1058](https://github.com/rjskene/pipeline/issues/1058)) ([b6d72f5](https://github.com/rjskene/pipeline/commit/b6d72f546559edd866c99019c75a8dbdcfad3cea))
* **hooks:** gate _command_has_worktree_dest on a resolved existing registered worktree ([#1067](https://github.com/rjskene/pipeline/issues/1067)) ([f63a75c](https://github.com/rjskene/pipeline/commit/f63a75ce37592d0d2011f9cbe62148b2b22ae822))
* **hooks:** gate _command_has_worktree_dest on a resolved existing registered worktree ([#1067](https://github.com/rjskene/pipeline/issues/1067)) ([402c928](https://github.com/rjskene/pipeline/commit/402c928b6e7b8ddb23bf8a6dab13fbcf8172505e))
* **model-routing:** default PIPELINE_PATH_B_SPLIT_ROLE to true in resolver ([#1064](https://github.com/rjskene/pipeline/issues/1064)) ([4bb01a2](https://github.com/rjskene/pipeline/commit/4bb01a2f2a8737cae0eb21c25f886c73360c330f))
* **model-routing:** disambiguate lock polysemy in shared high-uncertainty regex ([#1063](https://github.com/rjskene/pipeline/issues/1063)) ([f7ac842](https://github.com/rjskene/pipeline/commit/f7ac8426378a04c92ac275fafe20e62c8123e11a))
* **model-routing:** gate path-b needs-browser carve-out on the LABEL, not prose token mentions ([#1063](https://github.com/rjskene/pipeline/issues/1063)) ([13e4c4a](https://github.com/rjskene/pipeline/commit/13e4c4a39bca317af13f12e3a0f98a54a7609a27))
* **model-routing:** PATH B eligibility over-fires W2 on meta-issue prose (needs-browser token mentions + lock polysemy) — silently suppresses the [#1042](https://github.com/rjskene/pipeline/issues/1042) Sonnet default ([8b73c5f](https://github.com/rjskene/pipeline/commit/8b73c5f7682482359b4789d559b217921ae20ef9))
* **model-routing:** resolve-execute-dispatch.sh still defaults split-role to false — [#1057](https://github.com/rjskene/pipeline/issues/1057) flipped docs/config but the resolver code default is nominal-only ([d44bdca](https://github.com/rjskene/pipeline/commit/d44bdca926a27041251bb2b9375d45f2acc7787f))
* **plan-eval:** flag anchored README cross-references before plan approval ([4ea4a7f](https://github.com/rjskene/pipeline/commit/4ea4a7fcecec296b6768b07788fbccb29221aae0))
* **plan-eval:** flag anchored README cross-references before plan approval ([c86186f](https://github.com/rjskene/pipeline/commit/c86186f58409bb6ec80c7c77f46086fc8393b886))
* **split-role-gate:** emit unresolvable-base token when base ref absent from subprocess env ([#1066](https://github.com/rjskene/pipeline/issues/1066)) ([a6811a1](https://github.com/rjskene/pipeline/commit/a6811a1581a6faa7a0b28c490632ff13846888a4))
* **split-role-gate:** emit unresolvable-base token when PIPELINE_BASE_BRANCH not exported ([98b0344](https://github.com/rjskene/pipeline/commit/98b03444f61ed7068d6a6cda2dfa3fc080e1204e))
* **split-role:** carry GREEN plan-completeness scope to fullsend split-dispatch site ([#1065](https://github.com/rjskene/pipeline/issues/1065)) ([f23cba2](https://github.com/rjskene/pipeline/commit/f23cba2db3233687633dc817c2de8105f2c98321))
* **split-role:** gate split-role precondition on path + resolved dispatch shape ([#1076](https://github.com/rjskene/pipeline/issues/1076)) ([c091cd0](https://github.com/rjskene/pipeline/commit/c091cd04fc3d0b98df82a368bf33e78aece29317))
* **split-role:** gate split-role precondition on path + resolved dispatch shape ([#1076](https://github.com/rjskene/pipeline/issues/1076)) ([fb66e17](https://github.com/rjskene/pipeline/commit/fb66e17162db3506099705333faa1d83c60d2495))
* **split-role:** GREEN completes all approved-plan tasks incl. non-test deliverables ([#1065](https://github.com/rjskene/pipeline/issues/1065)) ([01aadac](https://github.com/rjskene/pipeline/commit/01aadac8d178d10b57b058e28ff069bcc3a00ce9))
* **split-role:** GREEN completes all approved-plan tasks incl. non-test deliverables ([#1065](https://github.com/rjskene/pipeline/issues/1065)) ([73d9f3c](https://github.com/rjskene/pipeline/commit/73d9f3c4ce83f369d69a0ddbe0871db9bf4df730))

## [0.23.11](https://github.com/rjskene/pipeline/compare/v0.23.10...v0.23.11) (2026-06-13)


### Bug Fixes

* **doctor:** insert reconciled knobs before set +a so they stay auto-exported ([#1051](https://github.com/rjskene/pipeline/issues/1051)) ([0e7428e](https://github.com/rjskene/pipeline/commit/0e7428e4cdfa5fb8d8108f9ee8d7dcc2ef609082))
* **doctor:** insert reconciled knobs before set +a so they stay auto-exported ([#1051](https://github.com/rjskene/pipeline/issues/1051)) ([e85665a](https://github.com/rjskene/pipeline/commit/e85665ab3bbb7e1e48ac02d8394474678345a426))

## [0.23.10](https://github.com/rjskene/pipeline/compare/v0.23.9...v0.23.10) (2026-06-13)


### Bug Fixes

* **doctor:** drop dead systemMessage banner; lead additionalContext relay with recognizable header ([#1047](https://github.com/rjskene/pipeline/issues/1047)) ([549fc61](https://github.com/rjskene/pipeline/commit/549fc6167ee7b1997074b18e3f7cc7bbfa007c33))

## [0.23.9](https://github.com/rjskene/pipeline/compare/v0.23.8...v0.23.9) (2026-06-13)


### Features

* **config:** add PIPELINE_DOCTOR_ON_UPDATE_ENABLED opt-out knob ([9c82fa7](https://github.com/rjskene/pipeline/commit/9c82fa79b15039cac8253f2d9a8e2e4837868196))
* **doctor:** add --fix config envvar reconcile (append-missing, never-overwrite) ([f03e21c](https://github.com/rjskene/pipeline/commit/f03e21c20d7d06687cab13c3c2cc8d44d63fcdb4))
* **doctor:** assemble version-change reconcile report for --fix config ([ec2c152](https://github.com/rjskene/pipeline/commit/ec2c152b8dfce88cd10afece1e1df80dfc91f4c8))
* **doctor:** detect plugin version-change (UserPromptSubmit) → inject doctor directive that seeds labels + reconciles envvars + reports changes ([5c091a7](https://github.com/rjskene/pipeline/commit/5c091a7837e8136bfda98af1329ab3a53269a9eb))
* **hooks:** add read-only doctor-on-update version-change detector ([12757a0](https://github.com/rjskene/pipeline/commit/12757a083dd52082aa1ef24b67d1e576954c29a7))
* **hooks:** register doctor-on-update on UserPromptSubmit + SessionStart ([24dbdea](https://github.com/rjskene/pipeline/commit/24dbdeaf54d8c176cee0b18ac8e27c05ac31b0cd))
* **init:** generate Sonnet-on-execute knobs active (opt-out) in fresh config for [#1042](https://github.com/rjskene/pipeline/issues/1042) ([12618f9](https://github.com/rjskene/pipeline/commit/12618f9174e89824488738cb44b1842cd3cac032))
* **model-routing:** add shared word-bound high-uncertainty regex helper ([8c551f6](https://github.com/rjskene/pipeline/commit/8c551f6a3d6083a71f1b2280f99adf2330b32aa4)), closes [#1039](https://github.com/rjskene/pipeline/issues/1039)
* **model-routing:** default execute model to Sonnet (opt-out) at the fullsend read-site for [#1042](https://github.com/rjskene/pipeline/issues/1042) ([2428d1e](https://github.com/rjskene/pipeline/commit/2428d1edbecf571a5606ca8bd2d36e272dcb622c))
* **model-routing:** ship Sonnet-on-execute as the default (opt-out), not opt-in ([7922a08](https://github.com/rjskene/pipeline/commit/7922a0812677a94a4c3bacb126f0654f0eb36e95))
* **model-routing:** ship Sonnet-on-execute knobs active (opt-out) in config example for [#1042](https://github.com/rjskene/pipeline/issues/1042) ([5a9a24d](https://github.com/rjskene/pipeline/commit/5a9a24d42461cca9ab56d0be0d36ff170063bdd2))


### Bug Fixes

* **lint:** exclude generated __pycache__/*.pyc from no-consumer-claude-writes scan ([b4cfb63](https://github.com/rjskene/pipeline/commit/b4cfb63ac60c3fd102d3b42e8118cb0175f91e20))
* **model-routing:** avoid forbidden needs-browser literal in [#1042](https://github.com/rjskene/pipeline/issues/1042) config example comment ([8f6a797](https://github.com/rjskene/pipeline/commit/8f6a79782a71e6042f399df4e967f17e8986dbad))
* **model-routing:** high-uncertainty eligibility regex substring-matches (authoring→auth, block→lock) — benign PATH B/classify issues fail-closed to Opus ([9f18d1d](https://github.com/rjskene/pipeline/commit/9f18d1d4584ee2ffcaa53fcb51c23c62572e9ef2))
* **model-routing:** source shared high-uncertainty regex in [#1042](https://github.com/rjskene/pipeline/issues/1042) test to satisfy the [#1039](https://github.com/rjskene/pipeline/issues/1039) drift guard ([6b72432](https://github.com/rjskene/pipeline/commit/6b7243283ad15bd7d3ac43e19e5887938c8e638f))
* **model-routing:** word-bound campaign fold-select high-uncertainty regex via shared helper ([5ffd7bb](https://github.com/rjskene/pipeline/commit/5ffd7bb6d4342a94ce5b9ed2a0b71be93ab85ced)), closes [#1039](https://github.com/rjskene/pipeline/issues/1039)
* **model-routing:** word-bound path-b high-uncertainty regex via shared helper ([0460a91](https://github.com/rjskene/pipeline/commit/0460a91ae4f540756744582913b7fb6ef7453a6d)), closes [#1039](https://github.com/rjskene/pipeline/issues/1039)
* **review:** reconcile split-role + forward-ref prose with the [#1042](https://github.com/rjskene/pipeline/issues/1042) Sonnet-default flip ([facedb1](https://github.com/rjskene/pipeline/commit/facedb1b23e5329418d73e0230b93ae6dceb34ea))

## [0.23.8](https://github.com/rjskene/pipeline/compare/v0.23.7...v0.23.8) (2026-06-13)


### Features

* **classify-issue:** autonomous needs-browser backstop ([#1015](https://github.com/rjskene/pipeline/issues/1015)) ([746d7a3](https://github.com/rjskene/pipeline/commit/746d7a3b006da5ef50e1e308a4e9a8e857530205))
* **create-issues:** filing-time needs-browser advisory ([#1015](https://github.com/rjskene/pipeline/issues/1015)) ([4170044](https://github.com/rjskene/pipeline/commit/4170044a1f079df437cf71de040b97b0368f3f66))
* **create-issues:** filing-time needs-browser advisory + classify-issue backstop ([#1015](https://github.com/rjskene/pipeline/issues/1015)) ([ebb75fb](https://github.com/rjskene/pipeline/commit/ebb75fb353c64afb3380403d7574e37430576ad8))
* **execute:** add check-branch-cruft pre-PR cruft guard ([#1028](https://github.com/rjskene/pipeline/issues/1028)) ([c5e63a2](https://github.com/rjskene/pipeline/commit/c5e63a203f6220540128f477516e0ce7da856614))
* **execute:** split-role TDD lane (Opus-locked red suite) + PATH B Sonnet-widen knob ([#881](https://github.com/rjskene/pipeline/issues/881)) ([fcc0c45](https://github.com/rjskene/pipeline/commit/fcc0c45991d0ce76b55a5aaf4d7a681f052847ef))
* **scripts:** add _resolve-config.sh shared PIPELINE_* config resolver ([5f22645](https://github.com/rjskene/pipeline/commit/5f22645634e2293d90e994fce900b81623cdee04)), closes [#1022](https://github.com/rjskene/pipeline/issues/1022)
* **split-role:** scripts/split-role-gate.sh eval-time git-invariant gate ([#881](https://github.com/rjskene/pipeline/issues/881)) ([30cdd46](https://github.com/rjskene/pipeline/commit/30cdd4672e6999b58bd7c08abb8142ac79084f61))


### Bug Fixes

* **classify-issue:** reword needs-browser backstop to avoid 'Advisory only' grep collision ([#1015](https://github.com/rjskene/pipeline/issues/1015)) ([5da3dac](https://github.com/rjskene/pipeline/commit/5da3dac33e1bb9475c18ae12688f5211ed66facc))
* **docs:** de-anchor README cross-links to satisfy the [#397](https://github.com/rjskene/pipeline/issues/397) no-anchored-refs guard ([#1030](https://github.com/rjskene/pipeline/issues/1030)) ([7e68279](https://github.com/rjskene/pipeline/commit/7e68279560de89a912d005bcf0737e8a7b198b3e))
* **execute:** add check-branch-cruft pre-PR guard against repo-root cruft sweep ([#1028](https://github.com/rjskene/pipeline/issues/1028)) ([9e5b94c](https://github.com/rjskene/pipeline/commit/9e5b94c0b81291e364cdef4cc54b2bc5bb13dfe7))
* **execute:** require explicit git add of plan paths + wire pre-PR cruft guard ([#1028](https://github.com/rjskene/pipeline/issues/1028)) ([3a45be7](https://github.com/rjskene/pipeline/commit/3a45be7fedd7525a3bf97b00d3eac7b1b5724ac9))
* **fullsend:** carry explicit-staging directive in inline-execute dispatch contract ([#1028](https://github.com/rjskene/pipeline/issues/1028)) ([a247b0b](https://github.com/rjskene/pipeline/commit/a247b0b7c8ff7e28c4a35aacb2a3c6d57188770c))
* **hooks:** remove vestigial CLAUDE_PLUGIN_ROOT fail-open in restrict_paths ([#966](https://github.com/rjskene/pipeline/issues/966)) ([43a5eb7](https://github.com/rjskene/pipeline/commit/43a5eb740c2c7256963c44d479bc7e8869663d51))
* **hooks:** restrict_paths — remove vestigial CLAUDE_PLUGIN_ROOT fail-open ([#966](https://github.com/rjskene/pipeline/issues/966)) ([1e87231](https://github.com/rjskene/pipeline/commit/1e87231dc613ab171a42014b6e9a8fc288c5cc1c))
* **scripts:** eval-screenshot + finalize-labels self-resolve PIPELINE_REPO ([03c4feb](https://github.com/rjskene/pipeline/commit/03c4feb7846b1438423c8617315a5233040f0cf6)), closes [#1022](https://github.com/rjskene/pipeline/issues/1022)
* **scripts:** helper scripts self-resolve PIPELINE_* from pipeline.config ([#1022](https://github.com/rjskene/pipeline/issues/1022)) ([4275048](https://github.com/rjskene/pipeline/commit/4275048dba8430265106d536e0012e96be634bf9))
* **scripts:** verify-execute-completion self-resolves PIPELINE_* from config ([4f1d211](https://github.com/rjskene/pipeline/commit/4f1d211c979b4abf26a3fba8e9d367c0c169b6b9)), closes [#1022](https://github.com/rjskene/pipeline/issues/1022)
* **split-role:** preserve screenshot awk-anchor + drop needs-browser config token ([#881](https://github.com/rjskene/pipeline/issues/881)) ([3ab4963](https://github.com/rjskene/pipeline/commit/3ab4963624699ccbf5534d68eb5d774ea59e1224))

## [0.23.7](https://github.com/rjskene/pipeline/compare/v0.23.6...v0.23.7) (2026-06-12)


### Features

* **usage-gate:** per-window enable flags (PIPELINE_USAGE_GATE_{SEVEN_DAY,FIVE_HOUR}_ENABLED) ([#1017](https://github.com/rjskene/pipeline/issues/1017)) ([8d61c2a](https://github.com/rjskene/pipeline/commit/8d61c2a0adb9fc4671f0c07f225d191fb393f988))
* **usage-gate:** per-window enable flags so the 7-day window can be muted while 5h still gates ([508796b](https://github.com/rjskene/pipeline/commit/508796b14496eba86cc291f6a0964fb98e50a362))
* **usage-gate:** recurring re-check resume + decision breadcrumb (resets_at is an unreliable ceiling) ([dca4d8c](https://github.com/rjskene/pipeline/commit/dca4d8c63b88dc47d19e8d70afcacf6be721fe00))
* **usage-gate:** recurring re-check resume cron replaces one-shot arming ([#1016](https://github.com/rjskene/pipeline/issues/1016)) ([b55ce4a](https://github.com/rjskene/pipeline/commit/b55ce4a5c609a172070d56432d24d0eda7b75722))
* **usage-gate:** write gated JSONL decision breadcrumb per invocation ([#1016](https://github.com/rjskene/pipeline/issues/1016)) ([c1f3618](https://github.com/rjskene/pipeline/commit/c1f3618564bd4b61bd66edfe29097aefd3a03a32))


### Bug Fixes

* **usage-gate:** spell out per-window var names in D2 to satisfy config-drift ([1296d95](https://github.com/rjskene/pipeline/commit/1296d95cac5aece0959c80039c2d85e4660a4db9))

## [0.23.6](https://github.com/rjskene/pipeline/compare/v0.23.5...v0.23.6) (2026-06-10)


### Features

* **fullsend:** usage-gate pre-flight + wave/leg boundary pause-resume ([#969](https://github.com/rjskene/pipeline/issues/969)) ([c5c1008](https://github.com/rjskene/pipeline/commit/c5c10080b242f745d82e5a5b7090322a32165365))
* **status:** relay usage-gate line advisory-only in housekeeping ([#969](https://github.com/rjskene/pipeline/issues/969)) ([2e89ca8](https://github.com/rjskene/pipeline/commit/2e89ca8e047c357ff625b7de3aeb77e1be8ca0a1))
* **usage-gate:** decision core — proceed/pause-5h/halt-7d over fixture signal ([#969](https://github.com/rjskene/pipeline/issues/969)) ([5a73b94](https://github.com/rjskene/pipeline/commit/5a73b94d505995d9247d4d918e6f04ec4e36cd76))
* **usage-gate:** fail-open skip paths + token-leak guard ([#969](https://github.com/rjskene/pipeline/issues/969)) ([c26cd21](https://github.com/rjskene/pipeline/commit/c26cd21a0d303b0a51b610a3e0e2fb7f5e8bac2c))
* **usage-gate:** live OAuth fetch with http-code/fetch-error mapping ([#969](https://github.com/rjskene/pipeline/issues/969)) ([d55669f](https://github.com/rjskene/pipeline/commit/d55669ffdf08652467b3a8ca3aca70eaca7922f2))
* **usage-gate:** pause at usage threshold, cron-resume after 5h reset; halt on 7d ([e4f4798](https://github.com/rjskene/pipeline/commit/e4f4798c58d9a37407363904aff9be296b46c19d))


### Bug Fixes

* **config:** declare PIPELINE_USAGE_GATE_ENABLED/THRESHOLD_PCT; unblock config-drift ([#969](https://github.com/rjskene/pipeline/issues/969)) ([d24da34](https://github.com/rjskene/pipeline/commit/d24da34b9f17735dc8064f29f566f4ae9e476fc0))
* **plan-waves:** hoist FILE_PATH_RE to catch bare paths, reject backticked reason symbols ([f92b708](https://github.com/rjskene/pipeline/commit/f92b70891655defc6a72e9333bc29c0e1dcb7c52))
* **plan-waves:** hoist FILE_PATH_RE to catch bare paths, reject backticked reason symbols ([1884504](https://github.com/rjskene/pipeline/commit/188450471c2f8481e229617e66e9a6c162f51120)), closes [#1006](https://github.com/rjskene/pipeline/issues/1006)
* **review:** degrade to skip when HOME is unset under set -u ([#969](https://github.com/rjskene/pipeline/issues/969)) ([3f410dd](https://github.com/rjskene/pipeline/commit/3f410dda4b22c5cee5b31608b4f8d51c7ac68864))

## [0.23.5](https://github.com/rjskene/pipeline/compare/v0.23.4...v0.23.5) (2026-06-10)


### Features

* **create-issues:** filing-time advisory suggesting needs-debug for undiagnosed defects ([#998](https://github.com/rjskene/pipeline/issues/998)) ([85d92fd](https://github.com/rjskene/pipeline/commit/85d92fd64ccc441f3ac9aa492e10e725bceaa05d))
* **create-issues:** filing-time needs-debug advisory for undiagnosed defects ([#998](https://github.com/rjskene/pipeline/issues/998)) ([20fa348](https://github.com/rjskene/pipeline/commit/20fa3485254bcca804d7e15220b6083c45bfc80f))
* **fullsend:** propagate --debug-first to dispatched plan-issue stage ([#997](https://github.com/rjskene/pipeline/issues/997)) ([b6bf761](https://github.com/rjskene/pipeline/commit/b6bf761006599f4c9c038b58285f79f1ebe4bcdc))
* **plan-issue:** add needs-debug/--debug-first root-cause diagnosis gate ([#997](https://github.com/rjskene/pipeline/issues/997)) ([4b1d4dc](https://github.com/rjskene/pipeline/commit/4b1d4dcb62295a39d4941cf27512e2f3112d7a1b))
* **plan-issue:** needs-debug label + --debug-first root-cause diagnosis before planning ([#997](https://github.com/rjskene/pipeline/issues/997)) ([2746c55](https://github.com/rjskene/pipeline/commit/2746c55fe3fce5331f75c063d58a8723903c580b))
* **status:** surface needs-debug Dbg column in render-status-table + seed needs-debug label in doctor ([#997](https://github.com/rjskene/pipeline/issues/997)) ([430ab79](https://github.com/rjskene/pipeline/commit/430ab79590ddf8884ac14226ca48e3a895b90021))


### Bug Fixes

* **pipeline:** run check-config-drift in execute-issue-plan Step 6 validation ([#996](https://github.com/rjskene/pipeline/issues/996)) ([55c8434](https://github.com/rjskene/pipeline/commit/55c8434b68e14ed9f99f40f24818daa23bc01869))
* **pipeline:** run check-config-drift in execute-issue-plan Step 6 validation ([#996](https://github.com/rjskene/pipeline/issues/996)) ([adec151](https://github.com/rjskene/pipeline/commit/adec151405d6a820178f497e534abed57393ea6f))
* **plan-issue:** wire --debug-first argv capture at Boot ([#997](https://github.com/rjskene/pipeline/issues/997)) ([0f47299](https://github.com/rjskene/pipeline/commit/0f47299a23d6bb2f333174e1c25428b5a24d41af))
* **status:** avoid embedding 'NOTES (non-default)' layout anchor in SKILL.md ([#997](https://github.com/rjskene/pipeline/issues/997)) ([ed6190a](https://github.com/rjskene/pipeline/commit/ed6190a656060875a04d501da2cc5b5b3d6392a7))
* **test:** scope ci-trust green-CI comment check to pipeline.config.example; live config needs only the line ([#1002](https://github.com/rjskene/pipeline/issues/1002)) ([50c031a](https://github.com/rjskene/pipeline/commit/50c031a05d71ef5f052fe177b8a56236427d678b))

## [0.23.4](https://github.com/rjskene/pipeline/compare/v0.23.3...v0.23.4) (2026-06-07)


### Features

* **spawn:** raise MemoryMax cap for browser agents under --spawn ([#961](https://github.com/rjskene/pipeline/issues/961)) ([8549b17](https://github.com/rjskene/pipeline/commit/8549b1700527629c5795f23984460e5585a7fe5b))


### Bug Fixes

* **auto-merge-gate:** dedupe statusCheckRollup by name to ignore superseded runs ([e2c49a2](https://github.com/rjskene/pipeline/commit/e2c49a20574b8c4686f11f13be206e7c858305da)), closes [#962](https://github.com/rjskene/pipeline/issues/962)
* **auto-merge-gate:** superseded check run blocks merge after PR-title edit (block-ci false positive) ([d9afd7e](https://github.com/rjskene/pipeline/commit/d9afd7e0bb5316981e436fb2f7c0f85158ef4a9d))
* **dynamic-effort:** exempt needs-browser from PATH B Sonnet execute downshift ([bcb29cf](https://github.com/rjskene/pipeline/commit/bcb29cfecf4c29e799bb99262b3db010533a62ac))
* **dynamic-effort:** exempt needs-browser issues from the Sonnet execute downshift ([0017cd3](https://github.com/rjskene/pipeline/commit/0017cd33f99ee307a82e11e915cecee7bdb5e736))
* **dynamic-effort:** mirror needs-browser execute exemption for PATH D in fullsend ([0119a39](https://github.com/rjskene/pipeline/commit/0119a394230bede94e6e18a0b052f08d049c7b0f))
* **hooks:** block ': &gt;' and '&gt;|' clobber idioms, keep plain '&gt;' allowed ([#965](https://github.com/rjskene/pipeline/issues/965)) ([6fa8dea](https://github.com/rjskene/pipeline/commit/6fa8dea99cc66370296aac4955fd7e0f460dddf8))
* **hooks:** block 'cp /dev/null' and 'dd of=' zeroing in block_deletions ([#965](https://github.com/rjskene/pipeline/issues/965)) ([d73da68](https://github.com/rjskene/pipeline/commit/d73da68976cb33f09059759b601c09caad176b1d))
* **hooks:** block 'sed -i' in-place rewrite; cover escape hatch + regressions ([#965](https://github.com/rjskene/pipeline/issues/965)) ([99c4a5c](https://github.com/rjskene/pipeline/commit/99c4a5ce836e3f894df1a83f260beccd67b6525c))
* **hooks:** block truncate -s 0 content-destruction in block_deletions ([#965](https://github.com/rjskene/pipeline/issues/965)) ([a79a492](https://github.com/rjskene/pipeline/commit/a79a492d027ac6641d4205d82023646bf7cb2133))
* **hooks:** block_deletions misses destructive rewrites/truncation (truncate, sed -i, cp /dev/null, : &gt;) ([43c3b36](https://github.com/rjskene/pipeline/commit/43c3b36e4b37e3bec3e5dc6f862951157b05cb55))
* **hooks:** close restrict_paths Bash-branch protected-file bypass ([#964](https://github.com/rjskene/pipeline/issues/964)) ([27e5bb7](https://github.com/rjskene/pipeline/commit/27e5bb7235174a43420ae136fc7e5a51d8d91e2a))
* **hooks:** guard fcntl import in subagent_log_utils, fail-open append_locked on win32 ([4ea2d2b](https://github.com/rjskene/pipeline/commit/4ea2d2b78e42ffa03b10e161d6d5a180eb1153c2))
* **hooks:** restrict_paths protected-file check is bypassable via Bash (Write/Edit-only) ([c4b306b](https://github.com/rjskene/pipeline/commit/c4b306b5b11e10b11eb079aad14d78ca6b523bfc))
* **hooks:** skip SIGALRM alarm in read_event_stdin on platforms without it ([c434a83](https://github.com/rjskene/pipeline/commit/c434a8344770b114ec506c5cb729464aaa760ddd))
* **hooks:** subagent_log_utils is POSIX-only (fcntl + SIGALRM) — Stop hooks traceback on Windows ([c39941f](https://github.com/rjskene/pipeline/commit/c39941f5dd2af0b3dd5a16dbc6a93a391cd4f325))
* **review:** align browser carve-out comment with the actual regex ([ebe5df4](https://github.com/rjskene/pipeline/commit/ebe5df43707a252b9ab920219c5d286f97e562fc))
* **review:** drop duplicated probe-comment line in spawn-claude ([#961](https://github.com/rjskene/pipeline/issues/961)) ([5d29802](https://github.com/rjskene/pipeline/commit/5d29802a79a7d8663ae515410281ac6da4cb13c3))
* **scripts:** finalize-issue-labels.sh stripped= count is fictitious and combined gh issue edit 422s, leaving stale labels ([7f4a60c](https://github.com/rjskene/pipeline/commit/7f4a60cbfe42baeb16365e83c89e0a5c23e976dc))
* **scripts:** query-then-remove labels in finalize-issue-labels so absent labels don't 422 the strip ([#963](https://github.com/rjskene/pipeline/issues/963)) ([3925b65](https://github.com/rjskene/pipeline/commit/3925b655b873afbbce4916163b3d6e7f8a56005b))


### Performance Improvements

* **evaluate-issue-pr:** trust green CI instead of re-running the full local suite — ~30min redundant eval ([273080c](https://github.com/rjskene/pipeline/commit/273080ce3538f3df06bf666049ddc2c7040b1594))
* **evaluate-issue-pr:** trust green CI rollup, skip full local suite re-run ([#957](https://github.com/rjskene/pipeline/issues/957)) ([ef6990e](https://github.com/rjskene/pipeline/commit/ef6990e70d83a7f243810c073db222b2bb17f4d1))

## [0.23.3](https://github.com/rjskene/pipeline/compare/v0.23.2...v0.23.3) (2026-06-04)


### Features

* **doctor:** --fix stdin-guards patches/re-syncs unguarded hook reads ([#917](https://github.com/rjskene/pipeline/issues/917)) ([20d54e4](https://github.com/rjskene/pipeline/commit/20d54e4812583bc357e6eebb4c70d9dd1325adb8))
* **doctor:** add agent_resource_caps capability check ([#918](https://github.com/rjskene/pipeline/issues/918)) ([f39926c](https://github.com/rjskene/pipeline/commit/f39926c5a4562d2a2c77798e50fff52a192edd96))
* **doctor:** detect unguarded hook stdin reads in consumer projects ([#917](https://github.com/rjskene/pipeline/issues/917)) ([0bd6880](https://github.com/rjskene/pipeline/commit/0bd68808e9cc301b4a6afc02c355cfd045d7c489))
* **dynamic-effort:** add path-b-execute-eligible blast-radius predicate for [#950](https://github.com/rjskene/pipeline/issues/950) low-blast gate ([e5ed0d1](https://github.com/rjskene/pipeline/commit/e5ed0d1fc290ea0bbd4597221502f84f601fc7ab))
* **dynamic-effort:** eligibility-gate Sonnet on PATH B execute — restrict downshift to the [#950](https://github.com/rjskene/pipeline/issues/950) low-blast lane ([4e475ca](https://github.com/rjskene/pipeline/commit/4e475caaefadef862a62f0f5295bfca0bcff8d96))
* **dynamic-effort:** gate PATH B Sonnet execute on path-b-execute-eligible low-blast predicate ([#955](https://github.com/rjskene/pipeline/issues/955)) ([13cbb65](https://github.com/rjskene/pipeline/commit/13cbb6582f5285f4b19fbc3999afd9e955395206))
* **fullsend:** default-off per-path execute model routing gate ([#868](https://github.com/rjskene/pipeline/issues/868)) ([b7ababd](https://github.com/rjskene/pipeline/commit/b7ababd25982e38f68e36846de952f282fa65530))
* **fullsend:** default-off per-path execute model routing gate ([#868](https://github.com/rjskene/pipeline/issues/868)) ([09fd0b8](https://github.com/rjskene/pipeline/commit/09fd0b8f2259bf5b2b8129408f2dbcec5c64191d))
* **hooks:** add fail-open read_event_stdin(timeout=5) helper ([#917](https://github.com/rjskene/pipeline/issues/917)) ([64b43a0](https://github.com/rjskene/pipeline/commit/64b43a03e63e9d9db293095802981efcc5a9e715))
* **spawn:** launch each agent in a resource-capped systemd-run scope ([#918](https://github.com/rjskene/pipeline/issues/918)) ([2f186de](https://github.com/rjskene/pipeline/commit/2f186deba8bec5fe7cc41c8f12640e76946269e1))
* **spawn:** launch each tmux agent inside the systemd-run scope ([#918](https://github.com/rjskene/pipeline/issues/918)) ([2349c24](https://github.com/rjskene/pipeline/commit/2349c2492de2aafdaef9ae22829af38866f08498))
* **spawn:** resolve per-agent systemd-run scope prefix with graceful degrade ([#918](https://github.com/rjskene/pipeline/issues/918)) ([c2b3f68](https://github.com/rjskene/pipeline/commit/c2b3f68701054be437a13850c80cbf76be3cc952))


### Bug Fixes

* evaluation fixes for [#917](https://github.com/rjskene/pipeline/issues/917) — drop now-unused json import in enforce-ci-wait.py ([6b4842c](https://github.com/rjskene/pipeline/commit/6b4842c46b171f681c72ed8d947be13bf875c355))
* **hooks:** bound all Python hook stdin reads with fail-open timeout ([#917](https://github.com/rjskene/pipeline/issues/917)) ([3f0f0c6](https://github.com/rjskene/pipeline/commit/3f0f0c6e00101b8bc413e6cbc16ac992ac800a32))
* **hooks:** bound hook stdin reads with fail-open timeout ([#917](https://github.com/rjskene/pipeline/issues/917)) ([286b825](https://github.com/rjskene/pipeline/commit/286b8251c259f36dd9dd1ae2084ab5f0e56c1a59))
* **hooks:** bound log-tool-use.sh stdin read with timeout ([#917](https://github.com/rjskene/pipeline/issues/917)) ([b0610cb](https://github.com/rjskene/pipeline/commit/b0610cb5b88400d9914de659041f1234a9fc9edc))
* **run-queue:** capture agent PGID at spawn, reap by stored PGID unconditionally ([#919](https://github.com/rjskene/pipeline/issues/919)) ([9e6a24e](https://github.com/rjskene/pipeline/commit/9e6a24eeb510c7d68cfcc59ae1a8bbe8f1851fc8))
* **test:** make agent-costs gate test hermetic against caller PIPELINE_LOGS_ENABLED ([31fce37](https://github.com/rjskene/pipeline/commit/31fce3781155f095320dc344fe2216d577e98e34))
* **test:** make agent-costs gate test hermetic against caller PIPELINE_LOGS_ENABLED ([d02146c](https://github.com/rjskene/pipeline/commit/d02146c51fbd387228853a0715d3bee4d756aa27))

## [0.23.2](https://github.com/rjskene/pipeline/compare/v0.23.1...v0.23.2) (2026-06-03)


### Features

* **verify:** add verify-execute-completion.sh orchestrator-side backstop ([#912](https://github.com/rjskene/pipeline/issues/912)) ([1bbd326](https://github.com/rjskene/pipeline/commit/1bbd32637667be502897c370e092e838becfe8e4))


### Bug Fixes

* **check-ci-fix-loop:** issue→PR resolution returns the latest open PR, not the issue's own PR, when multiple feature PRs are open concurrently ([945441e](https://github.com/rjskene/pipeline/commit/945441ef34a84f66f91ab0fe7f5bd3bcd7e3e534))
* **check-ci-fix-loop:** resolve issue→PR via own worktree branch, not latest open PR ([#909](https://github.com/rjskene/pipeline/issues/909)) ([bb892af](https://github.com/rjskene/pipeline/commit/bb892af5df3d69536fe6fa8ae823d9c37ddb0778))
* **fullsend:** add post-dispatch execute completion check + auto-recover ([#912](https://github.com/rjskene/pipeline/issues/912)) ([7f49d71](https://github.com/rjskene/pipeline/commit/7f49d71af4391763e6920284f9b0539c52e00522))
* **inline-execute:** terminal-state directive ([#764](https://github.com/rjskene/pipeline/issues/764)) is insufficient — inline execute agents still narrate-and-yield before opening the PR ([3dd0497](https://github.com/rjskene/pipeline/commit/3dd049711aebe24676f96de8c2c04c40c3188cd4))

## [0.23.1](https://github.com/rjskene/pipeline/compare/v0.23.0...v0.23.1) (2026-06-03)


### Features

* **campaign:** add standalone /pipeline:campaign skill deferring to shared machinery ([#904](https://github.com/rjskene/pipeline/issues/904)) ([b98ca37](https://github.com/rjskene/pipeline/commit/b98ca374932fcb383f1d504845c3d13128f63f65))
* **campaign:** extract standalone /pipeline:campaign skill; keep fullsend --campaign ([e0693b6](https://github.com/rjskene/pipeline/commit/e0693b68c9d4d59208dafd3fdbd3e2ca94f0d95a))
* **fullsend:** add end-of-campaign fold wave to campaign mode ([97f098e](https://github.com/rjskene/pipeline/commit/97f098ebf55da4467bac89e82547d036dbbd4687))
* **fullsend:** add fold-select subcommand to plan-campaign.sh ([91b9c00](https://github.com/rjskene/pipeline/commit/91b9c00f41fda43805bf33a4a0ab780f7264eb8d))
* **fullsend:** add PIPELINE_CAMPAIGN_MAX_FOLD config knob ([c324a7b](https://github.com/rjskene/pipeline/commit/c324a7b3efa466e9e074e3bc2e98d055df2faecb))
* **fullsend:** auto-fold filed bug issues into the live campaign ([f9b69de](https://github.com/rjskene/pipeline/commit/f9b69def8d92788a8bb60d8240143fafe4259da3))


### Bug Fixes

* **evaluate-issue-pr:** finalize-issue-labels.sh Step 11.3 silently no-ops when PIPELINE_REPO unexported into sourced subshell ([fe79e2e](https://github.com/rjskene/pipeline/commit/fe79e2eb0959224708ad6965b1c3a863098840cf))
* **evaluate-issue-pr:** pass --repo and surface WARN at Step 11.3 finalize call ([#888](https://github.com/rjskene/pipeline/issues/888)) ([6f3f7ce](https://github.com/rjskene/pipeline/commit/6f3f7ce555ec5bcb01119f3a7dbe6d172ba688ce))
* **finalize-issue-labels:** gh current-repo fallback + WARN on total failure ([#888](https://github.com/rjskene/pipeline/issues/888)) ([4c9417d](https://github.com/rjskene/pipeline/commit/4c9417d5b03d993eb44d06889ee1eed39f309a47))

## [0.23.0](https://github.com/rjskene/pipeline/compare/v0.22.3...v0.23.0) (2026-06-03)


### Features

* **ci:** extract parallel run-test-suite.sh with sentinel-file strict-fail ([08fad1f](https://github.com/rjskene/pipeline/commit/08fad1fdc9ac282b5df0ec7963508f491f42cfae))
* **inline-execute:** --spawn routes inline PATH C back to spawn-claude fan-out ([227b223](https://github.com/rjskene/pipeline/commit/227b2235cb5f5d740e6c892ca1cd6471bd0bf18b))
* **inline-execute:** conservative 1-2 concurrency cap for inline PATH C ([b111aa4](https://github.com/rjskene/pipeline/commit/b111aa4e6bd71f07828f07c39f8b5482f7ae428f))
* **inline-execute:** dispatch PATH C execute inline — flatten worker into orchestrator-owned tdd-implementer fan-out ([f94443e](https://github.com/rjskene/pipeline/commit/f94443e05cb4c68a34ecf5a80083ffe67365d287))
* **inline-execute:** fullsend routes PATH C execute inline by default ([fdca54a](https://github.com/rjskene/pipeline/commit/fdca54a4d8e383cda50811d563bf342af9ef7ea3))
* **inline-execute:** PATH C execute fans out inline from orchestrator by default ([a541214](https://github.com/rjskene/pipeline/commit/a54121463d886a37c3cccb13faea9d4150e25006))


### Bug Fixes

* **ci:** serial-retry parallel-pass failures to absorb SIGPIPE flakes ([82110cb](https://github.com/rjskene/pipeline/commit/82110cbcb6731a70d9e5336869ec28a3d5823a6d))
* **inline-execute:** per-leaf worktrees for PATH C fan-out — eliminate shared git-index race ([#896](https://github.com/rjskene/pipeline/issues/896)) ([cfa396e](https://github.com/rjskene/pipeline/commit/cfa396e9fea5440fae4539c539d929083b74ed8e))
* **review:** clarify runner two-phase doc + use dorny canonical negation filter ([7289534](https://github.com/rjskene/pipeline/commit/72895343ed781f0a52e0570eaa2617028a5d3509))
* **tests:** isolate shared state so suite is parallel-safe ([c654907](https://github.com/rjskene/pipeline/commit/c6549079952a8ed1a529773524c38bb18b022cc5))


### Performance Improvements

* **ci:** run parallel suite via run-test-suite.sh, cache apt/jq, path-filter tests job (guard always-on) ([78c2860](https://github.com/rjskene/pipeline/commit/78c2860acf481b9dda04a8587c3f1db1370aeb2f))
* **ci:** speed up the test suite — parallelize runner, path-filter, cache setup ([d0c0353](https://github.com/rjskene/pipeline/commit/d0c0353d0cb4946f955fa91a15c34804aa202147))


### Miscellaneous Chores

* release 0.23.0 ([fef7660](https://github.com/rjskene/pipeline/commit/fef76607dcec6f8863f4997e2aef7217aaf81afe))

## [0.22.3](https://github.com/rjskene/pipeline/compare/v0.22.2...v0.22.3) (2026-06-02)


### Features

* **status-table:** orphan first-level sort by stage — ready → human → brainstorm → later ([aa4273e](https://github.com/rjskene/pipeline/commit/aa4273e6640595f73778d57b6ad12446f9a2fa61))
* **status-table:** orphan first-level sort by stage ordinal ([724ad95](https://github.com/rjskene/pipeline/commit/724ad95fa4926d1520b728f81c0d9eefb51ff3d3)), closes [#883](https://github.com/rjskene/pipeline/issues/883)
* **tokenomics:** emit agent_id on forward inline records ([7158cc0](https://github.com/rjskene/pipeline/commit/7158cc0ed2ff8465326aeb761dde2d1c53ed07cd))
* **tokenomics:** emit agent_id on retroactive inline records ([e114cb7](https://github.com/rjskene/pipeline/commit/e114cb73fe80a08b092085f73af515954ae04967))


### Bug Fixes

* **boot:** prefer claude-pipeline-local cache glob to locate resolver in SKILL Boot snippets ([86f43c0](https://github.com/rjskene/pipeline/commit/86f43c0ab7ef6b4850591b63faf743b2ad6295a1))
* **ci-fix-loop:** query real gh pr checks state field instead of conclusion ([310f41d](https://github.com/rjskene/pipeline/commit/310f41ddf03c9af45d2502f08fc897af0225b521))
* **ci-fix-loop:** query real gh pr checks state field instead of conclusion ([c90ef1c](https://github.com/rjskene/pipeline/commit/c90ef1ca34f7437fce5f36384f75ddcfed6d49ac)), closes [#876](https://github.com/rjskene/pipeline/issues/876)
* **plugin-root:** dogfood tie-break misses in worktree subagents — execute/eval run stale published cache (0.21.6) ([8a55969](https://github.com/rjskene/pipeline/commit/8a559698ee27a03e99ffd2c5f8bfff5d194bd647))
* **plugin-root:** guard worktree git fallback against set -e abort ([#885](https://github.com/rjskene/pipeline/issues/885)) ([47e9703](https://github.com/rjskene/pipeline/commit/47e97030e0fe8cb9795655eec104c61877abfb0c))
* **plugin-root:** normalize worktree $PWD to main-repo root and export live projectPath in dogfood tie-break ([6478a67](https://github.com/rjskene/pipeline/commit/6478a674211715992a32d319c44a4d7afe87eca3))
* **test:** exclude claude-pipeline-local/pipeline cache path from namespace lint ([#878](https://github.com/rjskene/pipeline/issues/878)) ([7d09fda](https://github.com/rjskene/pipeline/commit/7d09fda2bc4471c23dbdace59d8c85a6cf2be5b8))
* **tokenomics:** dedup forward/retroactive pairs on agent_id ([#880](https://github.com/rjskene/pipeline/issues/880)) ([eb56ae3](https://github.com/rjskene/pipeline/commit/eb56ae358df76943c9bae95acc7e6296d4ece690))
* **tokenomics:** dedup forward/retroactive records on agent_id ([#880](https://github.com/rjskene/pipeline/issues/880)) ([ef8bb93](https://github.com/rjskene/pipeline/commit/ef8bb9330dfc605092fd8e47f10a80641cac5024))

## [0.22.2](https://github.com/rjskene/pipeline/compare/v0.22.1...v0.22.2) (2026-06-02)


### Features

* **fullsend:** add aggregate-signals subcommand to plan-campaign.sh ([8d61660](https://github.com/rjskene/pipeline/commit/8d6166052fbea8e831618f698caa79956c299614))
* **fullsend:** route end-of-campaign bug filing through deterministic create-issues subset ([83b7835](https://github.com/rjskene/pipeline/commit/83b7835b537192c6f4c442b7fbd5cc264b83477c))
* **fullsend:** route end-of-campaign bug filing through the create-issues flow (scope-check + grouping + templating) ([f440cdf](https://github.com/rjskene/pipeline/commit/f440cdfe52e02bda757603d17b64f908dd25ea1f))
* **merge:** add finalize-issue-labels.sh shared strip-set helper ([a95a372](https://github.com/rjskene/pipeline/commit/a95a3728172c02949c7cf258070c81b6e0c65035))
* **status-table:** sort orphans by ready then conventional-commit type ([5227f78](https://github.com/rjskene/pipeline/commit/5227f783476e0595d40d7b118efcf2c79dbb161e)), closes [#871](https://github.com/rjskene/pipeline/issues/871)
* **status-table:** sort orphans by ready/not-ready then conventional-commit type, drop scope bucketing ([cf4458c](https://github.com/rjskene/pipeline/commit/cf4458cd5958be9e7f17690ac0d88634f7255f50))


### Bug Fixes

* **merge:** auto-merge path strips full pipeline label set via shared helper ([c1e6646](https://github.com/rjskene/pipeline/commit/c1e6646e704d5930ace271ba5349874fead53044))
* **merge:** cleanup-worktree strips full pipeline label set via shared helper ([9e59468](https://github.com/rjskene/pipeline/commit/9e59468ffb65251b4b5bc59f704e83e87b7a28ed))
* **merge:** finish-manual-merge strips full pipeline label set via shared helper ([9cae78b](https://github.com/rjskene/pipeline/commit/9cae78bbfe8d93cd8cd5792f1caafbb6a9fba962))
* **merge:** guard CLAUDE_PLUGIN_ROOT in finalize-issue-labels call under set -u ([1a47fb9](https://github.com/rjskene/pipeline/commit/1a47fb963bbfd4b555bfb2250ceecff8a74765f0))
* **merge:** strip residual pipeline labels when a merged PR closes its issue ([cead8f9](https://github.com/rjskene/pipeline/commit/cead8f95eb1901cd71edb4931bd1298e079765ea))

## [0.22.1](https://github.com/rjskene/pipeline/compare/v0.22.0...v0.22.1) (2026-06-02)


### Features

* **usage-surface:** config keys in pipeline.config.example ([#725](https://github.com/rjskene/pipeline/issues/725)) ([11975be](https://github.com/rjskene/pipeline/commit/11975bef84c2c879fbc8e21ba60b638f136ec504))
* **usage-surface:** gate + graceful-degrade ([#725](https://github.com/rjskene/pipeline/issues/725)) ([c6f5c91](https://github.com/rjskene/pipeline/commit/c6f5c91ada63ca4cda1b85dca497dfa6514ba900))
* **usage-surface:** headroom + throttle-ETA projection ([#725](https://github.com/rjskene/pipeline/issues/725)) ([ef940e4](https://github.com/rjskene/pipeline/commit/ef940e4bdaa2ea9189e567e4f3bfb9b0f50e606c))
* **usage-surface:** rolling-window token sum with record_key dedup ([#725](https://github.com/rjskene/pipeline/issues/725)) ([6c6c349](https://github.com/rjskene/pipeline/commit/6c6c349a1a308ec03e5fbd517429d657498feebb))
* **usage-surface:** rolling-window usage read-out (dogfood, phase 1) — usage + headroom + throttle ETA ([66c36c0](https://github.com/rjskene/pipeline/commit/66c36c0b406d936b04403ea81e271172b627fa10))


### Bug Fixes

* **config:** CI gating toggles' documented default disagrees with code fallback (per [#762](https://github.com/rjskene/pipeline/issues/762) audit) ([702cc42](https://github.com/rjskene/pipeline/commit/702cc42bc8d4c618a345d7787ad074f2ebb02d90))
* **config:** default CI gating toggles ON when unset via colon-less fallback, preserve =""⇒OFF ([#858](https://github.com/rjskene/pipeline/issues/858)) ([9f678b2](https://github.com/rjskene/pipeline/commit/9f678b2781122ffea04bceabf380b854ae0b1ef3))

## [0.22.0](https://github.com/rjskene/pipeline/compare/v0.21.10...v0.22.0) (2026-06-02)


### ⚠ BREAKING CHANGES

* **run:** rename run skill to status, narrow to read-only, add --table

### Bug Fixes

* evaluation fixes for [#763](https://github.com/rjskene/pipeline/issues/763) — drop dead dispatch-routing.md link in housekeeping ref ([4e22802](https://github.com/rjskene/pipeline/commit/4e228025ef63150b08f47d11f0ba862d93ec6fa8))


### Code Refactoring

* **run:** rename run skill to status, narrow to read-only, add --table ([af292f2](https://github.com/rjskene/pipeline/commit/af292f28033de0e2803bd202740eafe2dfa4a88a))

## [0.21.10](https://github.com/rjskene/pipeline/compare/v0.21.9...v0.21.10) (2026-06-02)


### Features

* **create-issues:** auto-accept single-standalone issue creation ([8161bd9](https://github.com/rjskene/pipeline/commit/8161bd928b2f3988fb1c44b62a87b2ccce8f7935))
* **create-issues:** auto-accept single-standalone issue creation ([1684d96](https://github.com/rjskene/pipeline/commit/1684d9684255fa6c1fa287d6b877b48948f09300)), closes [#767](https://github.com/rjskene/pipeline/issues/767)
* **tokenomics:** add per-N and per-LOC columns to bucket table ([9eab2cd](https://github.com/rjskene/pipeline/commit/9eab2cd79b765f33069a9fa3688d813ca0651e67))
* **tokenomics:** add per-N and per-LOC columns to the --tokenomics bucket table ([48158a2](https://github.com/rjskene/pipeline/commit/48158a21dbb3408c356c60986e1ad2a692805e81))


### Bug Fixes

* **run:** status table must render verbatim in-session, not a re-summarized chat recap ([289b630](https://github.com/rjskene/pipeline/commit/289b63033c3326f6a2271a96374dd68ba4ed4042))
* **run:** status table must render verbatim in-session, not a re-summarized recap ([52d5e5d](https://github.com/rjskene/pipeline/commit/52d5e5deca6ac1d92d12bcf703d57ddbbf622a6e)), closes [#834](https://github.com/rjskene/pipeline/issues/834)

## [0.21.9](https://github.com/rjskene/pipeline/compare/v0.21.8...v0.21.9) (2026-06-02)


### Features

* **campaign:** ship per-path leg cap vars + regression guard ([6d68043](https://github.com/rjskene/pipeline/commit/6d68043b25cfc0443a18aaa1908a24c6b784a088))
* **fullsend:** --campaign mode — coordinated dependency-ordered fullsend legs under per-path caps ([a08eaff](https://github.com/rjskene/pipeline/commit/a08eaff8a7382e89753477c2b75d53180776e50d))
* **fullsend:** add --campaign coordinated-leg mode ([11a2c1d](https://github.com/rjskene/pipeline/commit/11a2c1ddbe2e936b67658a4ea77b4eaa15657c76))
* **plan-campaign:** BC per-path leg cap honored ([4a5a5bf](https://github.com/rjskene/pipeline/commit/4a5a5bfd897b6a2e4ef2faf93301d1fcfffe905d))
* **plan-campaign:** scoped-halt closure — multi-hop transitive fixpoint ([b1e2285](https://github.com/rjskene/pipeline/commit/b1e2285fa969c877a7cf4a349491ff85a385c962))
* **tokenomics:** add --emit-day-json and --history modes to cost-latency-report ([4d8d0f2](https://github.com/rjskene/pipeline/commit/4d8d0f2e0fd2c3882d3911dcab74c3d3a79169dd))
* **tokenomics:** add --until + --per-day windowing to cost-latency-report ([#831](https://github.com/rjskene/pipeline/issues/831)) ([ee830d9](https://github.com/rjskene/pipeline/commit/ee830d928e6fde8d0ddd01722e594335194373a4))
* **tokenomics:** add snapshot-tokenomics-history per-day store upsert ([4201187](https://github.com/rjskene/pipeline/commit/42011871ffcbfff53df6527e560f3ddf21fe66bd))
* **tokenomics:** per-day windowing for cost-latency-report (--until + --per-day) ([d247800](https://github.com/rjskene/pipeline/commit/d247800c19414096217c2aff0d1a9ecdd9393e37))
* **tokenomics:** persist per-day history snapshot so aggregates survive log pruning ([9f013f0](https://github.com/rjskene/pipeline/commit/9f013f0c6e87c537bfa5dfdad6f8eac4cfa75cb9))


### Bug Fixes

* **review:** wrap --history SKILL.md example with config gate prefix ([ddc6e3f](https://github.com/rjskene/pipeline/commit/ddc6e3f7670367478116339be0da3e75a46c594d))
* **tokenomics:** close retroactive-pruned half of inline cost reconciliation leak ([18cd138](https://github.com/rjskene/pipeline/commit/18cd13853f22c92b118273288cb301aac9fe23a1))
* **tokenomics:** suppress stranded retroactive lower-bound when a complete record already covers the agent ([#830](https://github.com/rjskene/pipeline/issues/830)) ([c1c0523](https://github.com/rjskene/pipeline/commit/c1c05239dc3fd460e00e51e6f0a6441d2594d58a))

## [0.21.8](https://github.com/rjskene/pipeline/compare/v0.21.7...v0.21.8) (2026-06-02)


### Features

* **run:** auto-cleanup merged worktrees on /pipeline:run, --keep-trees opt-out ([d0be52c](https://github.com/rjskene/pipeline/commit/d0be52c372f0e608f5f56fb25ba3f971c46dc8b3))
* **run:** auto-cleanup merged worktrees, --keep-trees opt-out ([#766](https://github.com/rjskene/pipeline/issues/766)) ([3ce522e](https://github.com/rjskene/pipeline/commit/3ce522ea0cb1acdea34f830572c36c1c8d43e3f9))


### Bug Fixes

* **auto-merge-gate:** self-source config + fail-safe empty PIPELINE_BASE_BRANCH ([#801](https://github.com/rjskene/pipeline/issues/801)) ([07fedbf](https://github.com/rjskene/pipeline/commit/07fedbff745861093b4881e26da4d35c63588b82))
* **auto-merge-gate:** spurious block-base-mismatch when PIPELINE_BASE_BRANCH not exported (config.example assigns without export) ([0e21f08](https://github.com/rjskene/pipeline/commit/0e21f08c6578648ab76a44509a9516f7b2b4addb))
* **cost-capture:** transcript-sum at agent-finish to true-up inline forward records ([#815](https://github.com/rjskene/pipeline/issues/815)) ([ed0d326](https://github.com/rjskene/pipeline/commit/ed0d326124161b151498db1e2b6e682f968e906d))
* **cost-capture:** true-up inline forward records from durable subagent transcript at agent-finish ([#815](https://github.com/rjskene/pipeline/issues/815)) ([18e2759](https://github.com/rjskene/pipeline/commit/18e27596bea6c43ede2068b9952c8143f6b89cdc))
* **evaluate-issue-pr:** swallow benign already-closed on merge ([2c23a07](https://github.com/rjskene/pipeline/commit/2c23a07814c0ec1f7adcbdb3fe5f823235b1a7d4))
* **evaluate-issue-pr:** swallow benign already-closed on merge ([9180cf0](https://github.com/rjskene/pipeline/commit/9180cf0cbce93a245254443fb7a46d989adcc8ba)), closes [#813](https://github.com/rjskene/pipeline/issues/813)
* **execute-issue-plan:** ban /tmp test-wait monitor in Step 6b body ([#814](https://github.com/rjskene/pipeline/issues/814)) ([c24a660](https://github.com/rjskene/pipeline/commit/c24a6600e869e5c62657a41a143ee9a219f9aa50))
* **general:** Boot snippet CLAUDE_PLUGIN_ROOT self-resolve is chicken-and-egg in consumer installs ([3a8e7e5](https://github.com/rjskene/pipeline/commit/3a8e7e5c60fc1178f9077cd260be565633bb0195))
* **inline-execute:** test-wait monitor output under /tmp is boundary-blocked → narrate-and-yield drop-out ([8132add](https://github.com/rjskene/pipeline/commit/8132addacc12c72562ff81199090c72c87ff4f4a))
* **parse-tracker-children:** gawk-only 3-arg match() breaks auto-close on mawk (Debian default awk) ([99b11cc](https://github.com/rjskene/pipeline/commit/99b11ccaa28b8593d8805227ace2e48886dd49ce))
* **parse-tracker-children:** POSIX-portable match()/substr for mawk ([e81719f](https://github.com/rjskene/pipeline/commit/e81719fa81d04e220a1599ec995d5850c96d0146)), closes [#800](https://github.com/rjskene/pipeline/issues/800)
* **pipeline-config:** export example vars via set -a so they cross process boundaries ([#801](https://github.com/rjskene/pipeline/issues/801)) ([9ea751d](https://github.com/rjskene/pipeline/commit/9ea751d7bea82320700312e3ae6e3efdcb0107ac))
* **plan-waves:** reword comment to avoid consumer-.claude path literal ([beccbd5](https://github.com/rjskene/pipeline/commit/beccbd5b031d7ab501adc897a5d8a45ac5bb7040))
* **plan-waves:** tighten --emit-edges file-path predicate to reject backtick prose ([ca29e00](https://github.com/rjskene/pipeline/commit/ca29e00a289347af411d36d7db949cf6fb88dd87))
* **plan-waves:** tighten file-path predicate to reject backtick prose ([725d706](https://github.com/rjskene/pipeline/commit/725d70673aee2f47624183e2c3af98078bc8ac42)), closes [#811](https://github.com/rjskene/pipeline/issues/811)
* **plugin-root:** anchor boot resolver via cache glob across all skills ([#810](https://github.com/rjskene/pipeline/issues/810)) ([2eccc2f](https://github.com/rjskene/pipeline/commit/2eccc2f21b79df197a065c9b7e2c125ce67176bd))
* **plugin-root:** anchor boot resolver via cache glob in run skill ([#810](https://github.com/rjskene/pipeline/issues/810)) ([47da0fb](https://github.com/rjskene/pipeline/commit/47da0fbc71a08f7e4587d2979b12308c49ff34d4))
* **plugin-root:** trim boot snippet comment to keep classify-issue under line cap ([#810](https://github.com/rjskene/pipeline/issues/810)) ([28f0c0e](https://github.com/rjskene/pipeline/commit/28f0c0e4550b45462bf11b35e8634d9dc2d0e734))
* **tokenomics:** scope cost/token tables to reconciled (usage_complete!=false) substrate ([e1cb32b](https://github.com/rjskene/pipeline/commit/e1cb32b171dfed29cc2f6e51d72dba64f38f4c32))

## [0.21.7](https://github.com/rjskene/pipeline/compare/v0.21.6...v0.21.7) (2026-06-01)


### Features

* combine + path-hint impact report with min-N verdict gate ([#757](https://github.com/rjskene/pipeline/issues/757)) ([f43c46b](https://github.com/rjskene/pipeline/commit/f43c46bdb35dad128fec6bfb64f58b890b816e2c))
* **create-classify:** measure combine-heuristic impact — issue-count, cache_creation, PR overhead ([cadb0cf](https://github.com/rjskene/pipeline/commit/cadb0cfa3372251a0e40a2e0221eae025dfe67ad))


### Bug Fixes

* **combine-hint-impact:** gate verdict on real cost coverage + derive live file counts ([#757](https://github.com/rjskene/pipeline/issues/757)) ([e6e3abb](https://github.com/rjskene/pipeline/commit/e6e3abb7c2682312357cefd7e9d7a2d7d205bdbc))

## [0.21.6](https://github.com/rjskene/pipeline/compare/v0.21.5...v0.21.6) (2026-06-01)


### Features

* **inline-execute:** add --spawn all-paths-run-queue branch to fullsend Step 6 ([88122af](https://github.com/rjskene/pipeline/commit/88122afd6ee8c047df2d11a7993ea6fecf03d978))
* **inline-execute:** add --spawn all-paths-run-queue branch to fullsend Step 7 ([6140320](https://github.com/rjskene/pipeline/commit/614032076abab47368850571f30b3ac0b7ca4fc1))
* **inline-execute:** add --spawn flag to fullsend for all-paths run-queue dispatch ([070f9ac](https://github.com/rjskene/pipeline/commit/070f9ac6e6bc014ae4fca4e0e864eb4f156f27d4))
* **inline-execute:** document fullsend --spawn in argv contract ([7dff503](https://github.com/rjskene/pipeline/commit/7dff503124d9ec4f137a83b576e91f4d306151bd))

## [0.21.5](https://github.com/rjskene/pipeline/compare/v0.21.4...v0.21.5) (2026-06-01)


### Features

* **classify:** read path-hint as overridable prior + record override rationale ([#759](https://github.com/rjskene/pipeline/issues/759)) ([3521d31](https://github.com/rjskene/pipeline/commit/3521d31fadb1264532ab3c888abc73ebcc0f569d))
* **create-classify:** make create-issues path-aware via advisory path-hint marker ([940667f](https://github.com/rjskene/pipeline/commit/940667f114f6e1be263df2ca71f276aa41b8e333))
* **create-issues:** emit advisory path-hint marker on clear A/B/C signal ([#759](https://github.com/rjskene/pipeline/issues/759)) ([d0e5f1f](https://github.com/rjskene/pipeline/commit/d0e5f1f216909d33528d664b24492a91f434c491))


### Bug Fixes

* **classify:** condense path-hint parse block + bump SKILL line cap to 290 ([#759](https://github.com/rjskene/pipeline/issues/759)) ([ec07c00](https://github.com/rjskene/pipeline/commit/ec07c00accda9c21275c71e1f3b3127afcf1488b))

## [0.21.4](https://github.com/rjskene/pipeline/compare/v0.21.3...v0.21.4) (2026-06-01)


### Features

* **token-cost:** inline-aware concurrency (honest lower-bound on point-interval inline) ([6b0899c](https://github.com/rjskene/pipeline/commit/6b0899c602bd49e02de3a0af45a675cdde2da411))
* **token-cost:** per-N token-bucket breakout on per-PATH table ([9915c31](https://github.com/rjskene/pipeline/commit/9915c31fd30c339d4ccd5c76fa6ab882bba9f5e0))
* **token-cost:** per-N token-bucket breakout on per-stage table (unpriced-honest) ([e730093](https://github.com/rjskene/pipeline/commit/e73009319c1aebbc7203e0feec03b5b483ec0b8f))
* **token-cost:** per-N token-bucket breakout on structure table (unpriced-honest inline) ([44d2405](https://github.com/rjskene/pipeline/commit/44d2405887a15a45625aa5b68efded6ebfa81e78))
* **token-cost:** render tokenomics durations in minutes ([31d9d10](https://github.com/rjskene/pipeline/commit/31d9d10aa0424f3985c0fc12a20771ae185775b5))
* **token-cost:** split task-latency by spawn vs inline structure (unpriced-honest inline) ([5eacb09](https://github.com/rjskene/pipeline/commit/5eacb09cc820477a7974dc4653c81fd6b525541c))
* **token-cost:** tokenomics report readability — minutes, per-N token-bucket breakouts, inline-aware concurrency + spawn/inline task-latency ([5836cb3](https://github.com/rjskene/pipeline/commit/5836cb338670728da27548e62f464fade136ecdd))
* **tokenomics:** inline agent costs read ~15-30x low until retroactive transcript-sum runs — surface lower-bound vs auto-backfill ([cbf3733](https://github.com/rjskene/pipeline/commit/cbf373332203d75da9b2ddf4b97f037cf8fe6a74))
* **tokenomics:** surface unreconciled lower-bound record count in coverage-health ([f704310](https://github.com/rjskene/pipeline/commit/f704310b8c07c6eff93e0c1697fe6775472f66ed))


### Bug Fixes

* **capture:** transcript-sum inline subagent costs instead of sidecar lower-bound ([b95a976](https://github.com/rjskene/pipeline/commit/b95a97641d322aba8c7b699823ad226206f6832b))

## [0.21.3](https://github.com/rjskene/pipeline/compare/v0.21.2...v0.21.3) (2026-06-01)


### Bug Fixes

* **tokenomics:** emit distinct stdout skip-marker on logging gate-skip ([#790](https://github.com/rjskene/pipeline/issues/790)) ([707a32e](https://github.com/rjskene/pipeline/commit/707a32e6ba6481761e52f7ed2daf8762fb2d7dd5))
* **tokenomics:** propagate gate vars into backfill/report scripts + surface gated skip ([#790](https://github.com/rjskene/pipeline/issues/790)) ([46c84b5](https://github.com/rjskene/pipeline/commit/46c84b545f70f755c8297b4a9859d491b411560c))
* **tokenomics:** skill boot doesn't propagate config vars to backfill/report scripts — silent no-op + PIPELINE_REPO error ([7363bd4](https://github.com/rjskene/pipeline/commit/7363bd4f356acfb2440015eaed5aeedf8487aac2))

## [0.21.2](https://github.com/rjskene/pipeline/compare/v0.21.1...v0.21.2) (2026-06-01)


### Bug Fixes

* **inline-execute:** mandate terminal-state directive on evaluate-issue-pr inline dispatch ([6518b2e](https://github.com/rjskene/pipeline/commit/6518b2ecf4cd250817a9e1cfe9b6582a79dea091))
* **inline-execute:** mandate terminal-state directive on evaluate-issue-pr inline dispatch ([a1b6cc7](https://github.com/rjskene/pipeline/commit/a1b6cc7c79528d7372dbd0e0ccffc35dff6191f5)), closes [#772](https://github.com/rjskene/pipeline/issues/772)

## [0.21.1](https://github.com/rjskene/pipeline/compare/v0.21.0...v0.21.1) (2026-06-01)


### Bug Fixes

* evaluation fixes for [#777](https://github.com/rjskene/pipeline/issues/777) — raise process-maps line cap 220→235 for new Dispatch transport section ([6c0ec76](https://github.com/rjskene/pipeline/commit/6c0ec76d7d82efd4d20e4b727241917a385b92be))

## [0.21.0](https://github.com/rjskene/pipeline/compare/v0.20.7...v0.21.0) (2026-06-01)


### Features

* **classify:** blast-radius B→D routing rule + high-uncertainty carve-out + mined exemplars ([#707](https://github.com/rjskene/pipeline/issues/707)) ([30bd6fe](https://github.com/rjskene/pipeline/commit/30bd6fe03b03c0a6d0505d995034740f0561dac2))
* **classify:** feature-based B→D routing — blast-radius rule + mined exemplars ([fdb5776](https://github.com/rjskene/pipeline/commit/fdb5776d949bcfe9107297f6348eeb2de2b62384))
* **cost-report:** --tokenomics B→D breakeven table ([ac0429c](https://github.com/rjskene/pipeline/commit/ac0429c9f64f65b0e93984ec12e69dd2a34e68bf))
* **cost-report:** --tokenomics bucket table (token-share vs cost-share) ([0162ded](https://github.com/rjskene/pipeline/commit/0162ded48a7a8568f8887cc212c258917361bccc))
* **cost-report:** --tokenomics concurrency assessment (observed overlap + ceiling) ([0e7f269](https://github.com/rjskene/pipeline/commit/0e7f2691f769df6f9b08568f52783c2cdbee80b8))
* **cost-report:** --tokenomics coverage-health block ([af520d5](https://github.com/rjskene/pipeline/commit/af520d55294f98d48d924307a5fba95f4511c13b))
* **cost-report:** --tokenomics mark+exclude headless session-lifetime durations ([5e99831](https://github.com/rjskene/pipeline/commit/5e9983120ff9abff2341da6e4f9f228adab45438))
* **cost-report:** --tokenomics net-out cache_read in per-PATH/issue size view ([6091b9a](https://github.com/rjskene/pipeline/commit/6091b9ae740a2fa5ad69648086b7e56ed6c5f319))
* **cost-report:** --tokenomics per-day + per-PR $ trend with outlier flagging ([5b806f3](https://github.com/rjskene/pipeline/commit/5b806f31a810e0c1b720819b00a87bd7a6ce086d))
* **cost-report:** --tokenomics per-stage cost table (token size nets out cache_read) ([751b79a](https://github.com/rjskene/pipeline/commit/751b79a55a251a3b2070fa012b29e5cd62241601))
* **cost-report:** --tokenomics structure table + stage×structure cross-tab ([e179645](https://github.com/rjskene/pipeline/commit/e179645bc20252d1f64eb795c7c9d63cfa1fde82))
* **cost-report:** config-driven per-model pricing; surface unpriced empty-model records ([c69adda](https://github.com/rjskene/pipeline/commit/c69adda3590637eba6c87e3324ddd352cdaef730))
* **cost-report:** dedup by (session_id,issue,stage) max-total before totaling ([5b33162](https://github.com/rjskene/pipeline/commit/5b33162bf856eb6f35c0105895732f5d3a2bdf34))
* **doctor:** route pipeline_config/labels_exist remediation to /pipeline:init ([#726](https://github.com/rjskene/pipeline/issues/726)) ([ec13a67](https://github.com/rjskene/pipeline/commit/ec13a676ed327eb89bc2c333dbdc1de29bdfaa95))
* **dogfood-fixtures:** add b1 alpha module (PATH B fixture) ([c4ef8fe](https://github.com/rjskene/pipeline/commit/c4ef8fedf91f98856a375ee9e85b382dc071930f))
* **dogfood-fixtures:** add b2 delta module (PATH B fixture) ([913da39](https://github.com/rjskene/pipeline/commit/913da3923f1171f1ecbbbf99392b9d2c068e95c4))
* **execute,classify:** collapsed-D carried-forward context + escalation backstop ([#700](https://github.com/rjskene/pipeline/issues/700)) ([1c75e56](https://github.com/rjskene/pipeline/commit/1c75e5638390de9a7a7328eb8aaf53068e1eb4f7))
* **fixture-b1:** add b1_beta fixture ([a9c4786](https://github.com/rjskene/pipeline/commit/a9c47860ae30c20f646b6ea6bbce4ce3ad73aa7a))
* **fixture-b1:** add b1_gamma sourcing alpha+beta ([824d2ff](https://github.com/rjskene/pipeline/commit/824d2ff0331a82be5f3fc71547cd5313b36b9093))
* **fixtures:** add b2 epsilon fixture ([7fe3b68](https://github.com/rjskene/pipeline/commit/7fe3b68ca9d8eb43d552ed9dde53948c583515cf))
* **fixtures:** add b2 harness + delta fixture ([ab599ee](https://github.com/rjskene/pipeline/commit/ab599ee8fa88fa99acb70420f5f9e4498524f343))
* **fixtures:** add b2 zeta fixture sourcing delta+epsilon ([973e149](https://github.com/rjskene/pipeline/commit/973e149bd5396ae2d9b280cc0bd069a018288384))
* **fullsend:** collapse PATH D classify+plan+execute into one foreground inline Agent, skip per-stage 1b dispatch ([#715](https://github.com/rjskene/pipeline/issues/715)) ([47fc465](https://github.com/rjskene/pipeline/commit/47fc46502e6780857622d3e07b0e62f3b810c456))
* **fullsend:** split-dispatch D inline foreground batch alongside B/C run-queue ([#700](https://github.com/rjskene/pipeline/issues/700)) ([27fe052](https://github.com/rjskene/pipeline/commit/27fe0526fc84a7a12601a81222d51caab02292ad))
* **init:** seed commented PIPELINE_PRICE_* override block into generated config ([#734](https://github.com/rjskene/pipeline/issues/734)) ([17a1bc7](https://github.com/rjskene/pipeline/commit/17a1bc77a65570d5d1efac6a77a68d729ec83b75))
* **inline-execute:** dispatch PATH B execute via inline Agent (no claude -p) ([bf250a4](https://github.com/rjskene/pipeline/commit/bf250a42a1df4baabdc9d54e34feee47ca992e08))
* **inline-execute:** move PATH B PR-eval to inline dispatch mode in evaluate-issue-pr ([#748](https://github.com/rjskene/pipeline/issues/748)) ([75cf076](https://github.com/rjskene/pipeline/commit/75cf0762834c4f14a289dcf5ab69fb8c1ca44da7))
* **inline-execute:** move PATH B to inline dispatch mode in execute-issue-plan ([#748](https://github.com/rjskene/pipeline/issues/748)) ([9eb55ef](https://github.com/rjskene/pipeline/commit/9eb55ef3dcb12e8166b5ccd0d0709dc13543bad2))
* **inline-execute:** route PATH B execute via inline Agent batch in fullsend ([#748](https://github.com/rjskene/pipeline/issues/748)) ([3aee533](https://github.com/rjskene/pipeline/commit/3aee533bba597c830732464f8e26871ab04f3070))
* **inline-execute:** route PATH B execute/PR-eval via inline Agent in run skill ([#748](https://github.com/rjskene/pipeline/issues/748)) ([dec111a](https://github.com/rjskene/pipeline/commit/dec111a5845fe4c164fdf85ed44be74e3738c4f7))
* **pipeline:** collapse PATH D ceremony — inline the quick-fix path, skip redundant re-contexting ([f4c7037](https://github.com/rjskene/pipeline/commit/f4c7037115d8a53b2ad9fa4d340d3da53e0174a5))
* **run:** collapse PATH D into single inline context, keep pr-eval separate ([#700](https://github.com/rjskene/pipeline/issues/700)) ([24b74db](https://github.com/rjskene/pipeline/commit/24b74db7be0b50d70252b7050ecd904a20d9326d))
* **run:** route PATH D through one collapsed inline classify+plan+execute Agent ([#715](https://github.com/rjskene/pipeline/issues/715)) ([b17b3fc](https://github.com/rjskene/pipeline/commit/b17b3fcd01b5d40c9a90d2a3351471532412b155))
* **token-cost:** add input/output/cache_read columns to per-day trend ([07470bc](https://github.com/rjskene/pipeline/commit/07470bc9c2df460d79dd43e9b5fbf73bf6563320))
* **token-cost:** add input/output/cache_read columns to per-PR trend ([ca8c926](https://github.com/rjskene/pipeline/commit/ca8c92660af4bb4aa4fb00ae9884580d187d3c49))
* **token-cost:** break out input/output/cache_read in per-issue size table ([6959cf9](https://github.com/rjskene/pipeline/commit/6959cf985e8e795357186d6660875d93a9f8857c))
* **token-cost:** break out input/output/cache_read token columns in per-issue size + trend tables ([9c9ada3](https://github.com/rjskene/pipeline/commit/9c9ada30a3cfbce9d2fa080e3a1be818b1ebcdd1))
* **token-cost:** JSON→markdown swap in helper payloads + dogfood reports (where no parse contract) ([c0cb99a](https://github.com/rjskene/pipeline/commit/c0cb99af3c9f1f11332ca041f4d5373bc49f001f))
* **token-cost:** terser ## Classification emit guidance ([#728](https://github.com/rjskene/pipeline/issues/728)) ([ee4b6d6](https://github.com/rjskene/pipeline/commit/ee4b6d655146443226089912a6db505aba07d4c2))
* **token-cost:** terser ## Evaluation emit guidance in evaluate-issue-pr ([#728](https://github.com/rjskene/pipeline/issues/728)) ([5528e99](https://github.com/rjskene/pipeline/commit/5528e99701a000152ecfffdecde5571fffc6fc2f))
* **token-cost:** terser ## Implementation Plan emit guidance ([#728](https://github.com/rjskene/pipeline/issues/728)) ([890bff6](https://github.com/rjskene/pipeline/commit/890bff6257f01f5fcedcfc2a1c7965ee28ea44db))
* **token-cost:** terser ## Plan Evaluation emit guidance ([#728](https://github.com/rjskene/pipeline/issues/728)) ([a68b2ed](https://github.com/rjskene/pipeline/commit/a68b2edafb1eca819d6f1d7a17e06edaf09141b5))
* **token-cost:** terser artifact templates — verbosity-trim plan/eval/classify skills ([2f92069](https://github.com/rjskene/pipeline/commit/2f92069683eb66be11e04b887433f23a3277a0cc))
* **tokenomics:** /pipeline:init seeds PIPELINE_PRICE_* override block into generated pipeline.config ([24b5305](https://github.com/rjskene/pipeline/commit/24b530592321ed6cf5a87b2d9a8ceb96a5746fab))
* **tokenomics:** /pipeline:tokenomics — dogfood usage-analysis skill (backfill + cost/latency report) ([b262d8c](https://github.com/rjskene/pipeline/commit/b262d8c40ac31cbec43aa2681752dc020d8e87db))
* **tokenomics:** /pipeline:tokenomics dogfood skill (backfill + report) ([3b5af78](https://github.com/rjskene/pipeline/commit/3b5af787dc8c258e3bb82ac092f4853f358aff70))


### Bug Fixes

* allowlist bare PIPELINE_PRICE drift token from test regex for [#734](https://github.com/rjskene/pipeline/issues/734) ([0158427](https://github.com/rjskene/pipeline/commit/0158427ffdbd63780f74b84a774f4afe42832513))
* **dogfood-fixtures:** add d1 quick utility (PATH D fixture) ([0f1eaaf](https://github.com/rjskene/pipeline/commit/0f1eaaf70a2deffa338ab534374c788881da93e9))
* **dogfood-fixtures:** add d2 echo utility (PATH D collapse validation) ([7b53cb8](https://github.com/rjskene/pipeline/commit/7b53cb87e8f37dcd6af8b2ca007395bbee50b0e0))
* **dogfood-fixtures:** add d2 echo utility (PATH D collapse validation) ([7dc86b2](https://github.com/rjskene/pipeline/commit/7dc86b234a5d14f34d7256aece658df027254a79)), closes [#718](https://github.com/rjskene/pipeline/issues/718)
* evaluation fixes for [#721](https://github.com/rjskene/pipeline/issues/721) — allowlist pipeline:tokenomics in namespace test ([38d9bc0](https://github.com/rjskene/pipeline/commit/38d9bc01024a7239a13e36b8a6c0bdec4bfb3b8b))
* **inline-execute:** inline agent cost undercounted — forward hook logs final-turn usage as usage_complete=true ([bd15853](https://github.com/rjskene/pipeline/commit/bd158530fa4f3bb7d2cf639725c0a4c7aa2dbfdb))
* **inline-execute:** mandate terminal-state directive in inline execute dispatch ([d862b89](https://github.com/rjskene/pipeline/commit/d862b89e05d6a6898997bb0267029c1d6f4120b3)), closes [#764](https://github.com/rjskene/pipeline/issues/764)
* **inline-execute:** mandate terminal-state directive in inline execute dispatch — kill narrate-and-yield drop-out ([b0a0ef7](https://github.com/rjskene/pipeline/commit/b0a0ef71b075d427fda4798a8cd003b3f1fbe5b6))
* **inline-execute:** stamp inline forward cost records usage_complete=false (lower-bound) ([2c651f4](https://github.com/rjskene/pipeline/commit/2c651f4bf106c7e5fdfc2bccacfc6730b798e06f))
* **pipeline:** [#715](https://github.com/rjskene/pipeline/issues/715) follow-ups — PIPELINE_REPO wrap on post-plan + exclude base-branch metadata ([#716](https://github.com/rjskene/pipeline/issues/716)) ([be169c4](https://github.com/rjskene/pipeline/commit/be169c4dbd06e3790e437fdef5e8532ccf47d81e))
* **pipeline:** PATH D collapse is contract-only — classify+plan+execute still run as separate contexts ([ae90c62](https://github.com/rjskene/pipeline/commit/ae90c62501938fdeda7f1c3fb2c849ac74fa6c0b))
* **plan-issue:** wrap post-plan.sh call with PIPELINE_REPO= to propagate into subshell ([#716](https://github.com/rjskene/pipeline/issues/716)) ([fd1f5df](https://github.com/rjskene/pipeline/commit/fd1f5df3ddd7cbb3fa01d68b275ad3cc6d0aaa98))
* **plan-waves:** guard empty-backtick Files-to-change grep under pipefail ([#730](https://github.com/rjskene/pipeline/issues/730)) ([c406bd0](https://github.com/rjskene/pipeline/commit/c406bd073f507f502c0acc20a9e9a4d1f15005f7))
* **plan-waves:** pipefail kills wave computation when a plan comment has no backtick-wrapped Files-to-change paths ([8ac7ab2](https://github.com/rjskene/pipeline/commit/8ac7ab23aad187c82c5fedbd054d15b4cb022bd3))
* **review:** harden blast-radius Test 1 to assert the rule body, not the heading ([#707](https://github.com/rjskene/pipeline/issues/707)) ([303c46c](https://github.com/rjskene/pipeline/commit/303c46c7f6a8b4b25c28d2a737ba9af7ded17fe1))
* **review:** scrub residual 'spawned PATH B' framing in run skill + process-maps; guard it ([#748](https://github.com/rjskene/pipeline/issues/748)) ([7952065](https://github.com/rjskene/pipeline/commit/79520650b931c44cb369054f4914ef574a1b2d03))
* **review:** tighten guard predicate + fail on empty report output ([#729](https://github.com/rjskene/pipeline/issues/729)) ([7df8b9a](https://github.com/rjskene/pipeline/commit/7df8b9ad34e28d614358458736df8f7ff141dd23))
* **setup-worktree:** exclude untracked .claude/base-branch via common-dir git exclude ([#716](https://github.com/rjskene/pipeline/issues/716)) ([b0603f0](https://github.com/rjskene/pipeline/commit/b0603f0077bcc7d502a0c0250fd29e3430717d0a))
* **token-cost:** drop missing-transcript skipped line from coverage-health ([2601240](https://github.com/rjskene/pipeline/commit/260124012469b3840832b05e92fdfe9d3e5d650b))
* **token-cost:** drop missing-transcript skipped line from coverage-health for [#746](https://github.com/rjskene/pipeline/issues/746) ([cf6cad6](https://github.com/rjskene/pipeline/commit/cf6cad62a512a0f62b0ece64a5f84bd38fd26f03))
* **tokenomics:** bake in Sonnet + Haiku list-price defaults — non-Opus models silently priced at Opus rates ([406b997](https://github.com/rjskene/pipeline/commit/406b997cc89aab335940cabd80aaafaf2d636f9c))
* **tokenomics:** bake in Sonnet/Haiku list-price defaults ([#733](https://github.com/rjskene/pipeline/issues/733)) ([d44240f](https://github.com/rjskene/pipeline/commit/d44240fd7763e7d779c522b8ad4d5de2ff93acdd))


### Miscellaneous Chores

* release 0.21.0 (inline-agent dispatch migration) ([#774](https://github.com/rjskene/pipeline/issues/774)) ([7e501f4](https://github.com/rjskene/pipeline/commit/7e501f454cc63bfd649817c972f082a79523cb56))

## [0.20.7](https://github.com/rjskene/pipeline/compare/v0.20.6...v0.20.7) (2026-05-31)


### Bug Fixes

* **dogfood-metrics:** dedup capture records on record_key before summing (last-write-wins) ([90a3a59](https://github.com/rjskene/pipeline/commit/90a3a5940e808da5b641352866185a91e0056bde)), closes [#698](https://github.com/rjskene/pipeline/issues/698)
* **dogfood-metrics:** default inline agent_type to general-purpose, mirroring log_subagent.py ([#699](https://github.com/rjskene/pipeline/issues/699)) ([772942b](https://github.com/rjskene/pipeline/commit/772942b1c611263bfb3499f147cb772b6270b9d9))
* **dogfood-metrics:** execute-stage tokens never reach the main capture log (worker writes to worktree, then cleaned up) ([a12e903](https://github.com/rjskene/pipeline/commit/a12e9035d984884440112d061bd35af2edad5855))
* **dogfood-metrics:** inline records inherit session model from orchestrator state sidecar ([#699](https://github.com/rjskene/pipeline/issues/699)) ([d8016e1](https://github.com/rjskene/pipeline/commit/d8016e15b37acade107b4c3783f252ab0c1d068c))
* **dogfood-metrics:** inline-stage model/agent_type provenance empty despite [#691](https://github.com/rjskene/pipeline/issues/691) ([39834df](https://github.com/rjskene/pipeline/commit/39834dfac5afcd1da4f0e27b8ea06b9ce725823b))
* **dogfood-metrics:** record_key not unique — re-run stages double-counted in per-issue token totals ([d4a99c5](https://github.com/rjskene/pipeline/commit/d4a99c56b6b0d4a06ca81081baf62cdaea6b9e2a))
* **dogfood-metrics:** resolve agent-cost OUTPUT log to git common-dir main worktree so execute records survive worktree prune ([#697](https://github.com/rjskene/pipeline/issues/697)) ([d700b1d](https://github.com/rjskene/pipeline/commit/d700b1da3729134f7f266ce955dbcd88d3870037))
* **review:** preserve session model on a model-less subsequent Stop ([#699](https://github.com/rjskene/pipeline/issues/699)) ([7e02028](https://github.com/rjskene/pipeline/commit/7e020287120d33e204444673548c7cded2723a3d))
* **run-queue:** [#636](https://github.com/rjskene/pipeline/issues/636) executor-reap grace logic silently kills evaluator workers mid-CI-wait (issue already pr-open) ([9e78c70](https://github.com/rjskene/pipeline/commit/9e78c70287d7df674004d5cc895ca3d770faa6f9))
* **run-queue:** require observed in-progress-&gt;pr-open transition before reaping a worker as a finished executor ([#694](https://github.com/rjskene/pipeline/issues/694)) ([936b72e](https://github.com/rjskene/pipeline/commit/936b72e829754d54e8dcf2f1479d1be83b9837e0))

## [0.20.6](https://github.com/rjskene/pipeline/compare/v0.20.5...v0.20.6) (2026-05-30)


### Features

* **auto-merge:** add finish-manual-merge.sh for post-merge bookkeeping ([f34a614](https://github.com/rjskene/pipeline/commit/f34a614e220cff317b7a5e86703eb3f855bde572)), closes [#655](https://github.com/rjskene/pipeline/issues/655)
* **auto-merge:** helper to replicate gate bookkeeping after a manual merge ([c3b3b07](https://github.com/rjskene/pipeline/commit/c3b3b070ec8ded6f3c2f265463833fe88038f846))
* **auto-merge:** NO_VERDICT mode skips verdict gate for hotfix lane ([#659](https://github.com/rjskene/pipeline/issues/659)) ([66857c3](https://github.com/rjskene/pipeline/commit/66857c3a757c5d114f926b4fdb6b03beb3cb1ae1))
* **hotfix:** opt-in auto-merge on green CI (no evaluator verdict) ([0db1a8f](https://github.com/rjskene/pipeline/commit/0db1a8f87aac414b22dc16bd23da4fbfa637ce59))
* **hotfix:** parse opt-in --auto-merge flag in Step 1 ([#659](https://github.com/rjskene/pipeline/issues/659)) ([5470ab8](https://github.com/rjskene/pipeline/commit/5470ab87225e465759cdca172565452b9131b0e3))
* **hotfix:** Step 6.5 opt-in CI-only auto-merge with explicit issue close ([#659](https://github.com/rjskene/pipeline/issues/659)) ([22633fa](https://github.com/rjskene/pipeline/commit/22633fa5d7f829587f69185a47caec714005ba35))


### Bug Fixes

* **dogfood-metrics:** inline forward cost records carry empty ts_start/ts_end → per-run time-windowing silently drops 100% of subagent rows ([8e74d77](https://github.com/rjskene/pipeline/commit/8e74d77d94e0d1bb396a0ba6124f72314211d553))
* **dogfood-metrics:** inline forward cost records lose provenance — agent_type always "unknown", model always empty ([71c52a8](https://github.com/rjskene/pipeline/commit/71c52a82ffff18d241fb6ed22a40001ecc21bc8f))
* **dogfood-metrics:** read agent_type from nested tool_input.subagent_type in build_record ([#691](https://github.com/rjskene/pipeline/issues/691)) ([5bfe69a](https://github.com/rjskene/pipeline/commit/5bfe69a36506e27db103cb6fb23e48a93bc6aeac))
* **dogfood-metrics:** stamp inline forward ts_end at emit time + backfill ts_start for record_key entropy ([#690](https://github.com/rjskene/pipeline/issues/690)) ([3c22dd6](https://github.com/rjskene/pipeline/commit/3c22dd650045f9722fad510c35cea9071354077c))
* **enforce-ci-wait:** stop instructing run_in_background in CI-wait remediation ([#684](https://github.com/rjskene/pipeline/issues/684)) ([4146561](https://github.com/rjskene/pipeline/commit/41465612b1eae5d17d7c55d93b031d573f06392a))
* **evaluate-issue-pr:** evaluator subagent ends its turn on the CI-wait step instead of completing the verdict+merge ([5f8b468](https://github.com/rjskene/pipeline/commit/5f8b4684c4bc1696c7cd970701a1638e7ca2a5ad))
* **evaluate-issue-pr:** run Step 5b CI-wait foreground so the subagent completes verdict+merge in-turn ([#684](https://github.com/rjskene/pipeline/issues/684)) ([dc77687](https://github.com/rjskene/pipeline/commit/dc77687e2a56e0a62cf2be184f77f6f465530694))
* **run-queue:** route single-issue queues through the poll loop so they block to queue-complete ([#685](https://github.com/rjskene/pipeline/issues/685)) ([b9f2e55](https://github.com/rjskene/pipeline/commit/b9f2e557361e4cc8cc7729c8bf9841428b068b1a))
* **run-queue:** single-issue queue exits 0 immediately instead of blocking to queue-complete ([1b7d1ac](https://github.com/rjskene/pipeline/commit/1b7d1acdf2b4108ef8b329f5721091a726a3536f))

## [0.20.5](https://github.com/rjskene/pipeline/compare/v0.20.4...v0.20.5) (2026-05-30)


### Features

* **audit-compliance:** enforce test-first commit ordering with WEAK verdict ([#640](https://github.com/rjskene/pipeline/issues/640)) ([86e075f](https://github.com/rjskene/pipeline/commit/86e075f5dc8ab65038342c240f38551f107d833b))
* **compliance-audit:** enforce red→green commit ordering (test-before-source), not just test-presence ([b1916c6](https://github.com/rjskene/pipeline/commit/b1916c6a43123851222726ae478788a104ee27ea))
* **compliance-backfill:** surface WEAK column + widen rate denominator ([#640](https://github.com/rjskene/pipeline/issues/640)) ([8dbd22f](https://github.com/rjskene/pipeline/commit/8dbd22fa09bb49d88d17e9c7ecfa06f76909c5f0))
* **dogfood-metrics:** add forward SubagentStop/Stop cost-capture hook ([#642](https://github.com/rjskene/pipeline/issues/642)) ([756d080](https://github.com/rjskene/pipeline/commit/756d0806e12293e1b7487df573c3311c5269487b))
* **dogfood-metrics:** add gh + capture-log loaders and fixtures ([#643](https://github.com/rjskene/pipeline/issues/643)) ([82accda](https://github.com/rjskene/pipeline/commit/82accdadd194a7149ea8c1a4524dd3673b06a06f))
* **dogfood-metrics:** add orchestrator row to cost-latency stage table ([#662](https://github.com/rjskene/pipeline/issues/662)) ([b74a3a3](https://github.com/rjskene/pipeline/commit/b74a3a3c07b75659e070aa8cb91643de65cf3761))
* **dogfood-metrics:** add retroactive agent cost parser ([#642](https://github.com/rjskene/pipeline/issues/642)) ([f1b30c3](https://github.com/rjskene/pipeline/commit/f1b30c39e277d6d0cc66870fc17eacbe5b2dc634))
* **dogfood-metrics:** add token-usage lib (sum/slug/stage/issue) ([#642](https://github.com/rjskene/pipeline/issues/642)) ([4396e92](https://github.com/rjskene/pipeline/commit/4396e92a694f0fe211e662759c5fa380157b6647))
* **dogfood-metrics:** build per-issue rows with ceremony + over-served flags ([#643](https://github.com/rjskene/pipeline/issues/643)) ([2e66678](https://github.com/rjskene/pipeline/commit/2e666785be178c62997e97d975d04962699a6d3b))
* **dogfood-metrics:** capture orchestrator/main-agent inline cost (PostToolUse(Agent) only sees subagents) ([1bbb8b8](https://github.com/rjskene/pipeline/commit/1bbb8b83bfa2fd7b7cfdfbfa5c2f5c3911e7a6b2))
* **dogfood-metrics:** cost & latency report — tokens/LOC/time per issue & stage, over-served outliers ([14b47dc](https://github.com/rjskene/pipeline/commit/14b47dc4056697d5b245285d826715a91a9ceb37))
* **dogfood-metrics:** feed cost/latency columns into metrics-snapshot ([#643](https://github.com/rjskene/pipeline/issues/643)) ([84caaa1](https://github.com/rjskene/pipeline/commit/84caaa1987406e4c81e02651bbec868798de061e))
* **dogfood-metrics:** per-issue/per-stage token + wall-clock capture ([bdd4cd2](https://github.com/rjskene/pipeline/commit/bdd4cd2dd2626e6b633b01cfba137bb60a8c0fdd))
* **dogfood-metrics:** per-session delta state so repeated Stop fires don't double-count ([#662](https://github.com/rjskene/pipeline/issues/662)) ([f668714](https://github.com/rjskene/pipeline/commit/f668714b64ba7e3a036ddbad61cbc6a86532cdef))
* **dogfood-metrics:** re-register Stop hook for orchestrator cost capture ([#662](https://github.com/rjskene/pipeline/issues/662)) ([3c5a886](https://github.com/rjskene/pipeline/commit/3c5a886f9833b23d1a24a7b86231e85fb8b02f88))
* **dogfood-metrics:** render aggregate tables, TOP-N, and over-served outliers ([#643](https://github.com/rjskene/pipeline/issues/643)) ([367d511](https://github.com/rjskene/pipeline/commit/367d511ec252c1d5d1ec1174fd77731c5729d0e2))
* **dogfood-metrics:** scaffold cost-latency-report.sh ([#643](https://github.com/rjskene/pipeline/issues/643)) ([7aea1a0](https://github.com/rjskene/pipeline/commit/7aea1a089b5673686c673d16e9a111e13c112c05))
* **metrics-snapshot:** strict test-first pass-rate + compliance_weak_count ([#640](https://github.com/rjskene/pipeline/issues/640)) ([37f3fdf](https://github.com/rjskene/pipeline/commit/37f3fdf3d462f0ebd8d868500fa3fd1875a96361))
* **run-queue:** add executor reap grace knob and PR_OPEN_POLLS state ([#636](https://github.com/rjskene/pipeline/issues/636)) ([2387cfa](https://github.com/rjskene/pipeline/commit/2387cfae5f1bd1eb0c7ce0a43321e8303bd7fe4c))
* **run-queue:** add executor_finished_terminal predicate ([#636](https://github.com/rjskene/pipeline/issues/636)) ([8ffe65b](https://github.com/rjskene/pipeline/commit/8ffe65b1b3e0861142e837710ef2e41c2053e726))
* **run-queue:** reap executor lingering past pr-open after grace window ([#636](https://github.com/rjskene/pipeline/issues/636)) ([4f573db](https://github.com/rjskene/pipeline/commit/4f573dbdb46aadd1b804dc095c552b8d2060f2ff))


### Bug Fixes

* **dogfood-metrics:** adapt cost-latency reader to merged [#642](https://github.com/rjskene/pipeline/issues/642) capture schema ([1f47d70](https://github.com/rjskene/pipeline/commit/1f47d70f43e1b0348b0fa58efa0c3aa752b0d820))
* **dogfood-metrics:** capture cost on PostToolUse(Agent) — SubagentStop lacks usage/description ([#660](https://github.com/rjskene/pipeline/issues/660)) ([5801964](https://github.com/rjskene/pipeline/commit/58019649ebb95207aed701b26359d71fac486beb))
* **dogfood-metrics:** cost-latency-report per-stage join silently drops orchestrator records (issue:"") ([7d4b6e0](https://github.com/rjskene/pipeline/commit/7d4b6e08d16fe709816fd43dd43a2c01272a48f1))
* **dogfood-metrics:** emit null orchestrator duration_ms, not calendar-span latency ([#667](https://github.com/rjskene/pipeline/issues/667)) ([0c9d6b8](https://github.com/rjskene/pipeline/commit/0c9d6b8ce4f7eef26ac8fcd1655c699a61427b0e))
* **dogfood-metrics:** exclude pre-fix orchestrator records (non-null duration) from cost-latency report ([#678](https://github.com/rjskene/pipeline/issues/678)) ([48d29dd](https://github.com/rjskene/pipeline/commit/48d29dd68dd56bbecb72094cc1f4d16c9034716e))
* **dogfood-metrics:** first-token-position wins for multi-stage descriptions ([#642](https://github.com/rjskene/pipeline/issues/642)) ([b94ae7e](https://github.com/rjskene/pipeline/commit/b94ae7eb91f9283d0d96b9538da3d34ab22f61b0))
* **dogfood-metrics:** group orchestrator cost-latency rows by session_id, not issue ([#678](https://github.com/rjskene/pipeline/issues/678)) ([870ced3](https://github.com/rjskene/pipeline/commit/870ced37844e0a15920ab0675a7fa0dc129af0b5))
* **dogfood-metrics:** log_subagent.py logs duration 0 — reads tool_response.total_duration_ms (null), not top-level duration_ms ([f4d58a5](https://github.com/rjskene/pipeline/commit/f4d58a58cbcc3a978fdfa3b6f478e0ce9b557fbd))
* **dogfood-metrics:** log_subagent.py sources duration from top-level duration_ms ([#663](https://github.com/rjskene/pipeline/issues/663)) ([5998ab0](https://github.com/rjskene/pipeline/commit/5998ab031e37c22dcce780a0764d2dae8c02c6ab))
* **dogfood-metrics:** orchestrator duration_ms spans calendar session life, not compute time ([9f0896c](https://github.com/rjskene/pipeline/commit/9f0896c262cd9adb7154f8b44b8503bdfa468b0a))
* **dogfood-metrics:** orchestrator row in cost-latency-report sums all-time pre-fix records → 257M tokens / 387h duration ([cb9f92f](https://github.com/rjskene/pipeline/commit/cb9f92fc4e54fb31f6ef2fbf883f433a015bd137))
* **dogfood-metrics:** orchestrator tokens.total is work-total (exclude per-turn cache_read re-count) ([ded5fb7](https://github.com/rjskene/pipeline/commit/ded5fb781d291c9af6f213eb1dceb9fab0f3ee60)), closes [#668](https://github.com/rjskene/pipeline/issues/668)
* **dogfood-metrics:** orchestrator tokens.total is work-total, exclude cache_read re-count ([#668](https://github.com/rjskene/pipeline/issues/668)) ([d4936f2](https://github.com/rjskene/pipeline/commit/d4936f21341eae577355c8ed239fadf135c50017))
* **dogfood-metrics:** pass Path to append_locked so forward records persist ([#642](https://github.com/rjskene/pipeline/issues/642)) ([f8fbd52](https://github.com/rjskene/pipeline/commit/f8fbd52fcd96d1dd1ac604cb452f9407415de996))
* **dogfood-metrics:** register SubagentStop/Stop cost hook in dogfood settings ([#642](https://github.com/rjskene/pipeline/issues/642)) ([dc3bcf7](https://github.com/rjskene/pipeline/commit/dc3bcf77693dcd678a11733e4716b1d540c72ce5))
* **dogfood-metrics:** relabel orchestrator slow-stage line + annotate cache_read asymmetry ([#678](https://github.com/rjskene/pipeline/issues/678)) ([1b7d64f](https://github.com/rjskene/pipeline/commit/1b7d64f17ca2a51f1e2806c4c69f8461970e168a))
* **dogfood-metrics:** resolve PIPELINE_LOGS_ENABLED from pipeline.config in cost hook ([#657](https://github.com/rjskene/pipeline/issues/657)) ([118eeac](https://github.com/rjskene/pipeline/commit/118eeac4fc7ab63acbe376814a85431046f9a1dd))
* **dogfood-metrics:** surface orchestrator issue:"" records in per-stage join ([#669](https://github.com/rjskene/pipeline/issues/669)) ([7583a68](https://github.com/rjskene/pipeline/commit/7583a68b276e763e433fb7bfc61f91b14bb2b71d))
* **executor:** execute-issue-plan full-suite verification hangs on interactive tests + spawns concurrent self-colliding suite runs ([8edbfbc](https://github.com/rjskene/pipeline/commit/8edbfbc23f454d60ee3309cf3d45f820f49206a6))
* **executor:** make the spawn-claude tmux timeout configurable via PIPELINE_EXECUTOR_TIMEOUT_SECONDS ([#656](https://github.com/rjskene/pipeline/issues/656)) ([5a39421](https://github.com/rjskene/pipeline/commit/5a3942189069acb1080a4babb50c1f3e4af3c907))
* **executor:** raise or checkpoint the hardcoded 90-min PATH C executor timeout ([d52e186](https://github.com/rjskene/pipeline/commit/d52e1862ad8dd4a6461aa5b5428ac7f557cddbc2))
* **executor:** scope+stdin-guard+serialize execute-issue-plan verification ([#677](https://github.com/rjskene/pipeline/issues/677)) ([e30bb42](https://github.com/rjskene/pipeline/commit/e30bb42fc4eefe1ecbbc2dd92ffc0e609b124cd2))
* **fullsend:** match verdict-neutral manual-merge-required token in wake-loop doc ([ebeda93](https://github.com/rjskene/pipeline/commit/ebeda9354be1551c1f41239a7022009f8ea4b63a))
* **migrate:** bound prompt_one read on non-tty stdin so it can't hang ([#676](https://github.com/rjskene/pipeline/issues/676)) ([5cead1a](https://github.com/rjskene/pipeline/commit/5cead1aecd9bc671ec689f622ac2bb6a4048b394))
* **migrate:** migrate-from-subtree.sh prompt_one read hangs when stdin is a non-tty open pipe ([d411382](https://github.com/rjskene/pipeline/commit/d4113828278a4ed9e89e571833bddff892c611d1))
* **review:** correct Scenario 10 comment to reflect single orchestrator record ([#669](https://github.com/rjskene/pipeline/issues/669)) ([deebf9e](https://github.com/rjskene/pipeline/commit/deebf9e3d080b665d70e2f6871a238dfeaed1f4d))
* **review:** document PIPELINE_EXECUTOR_REAP_GRACE_POLLS in config example ([#636](https://github.com/rjskene/pipeline/issues/636)) ([6d5a784](https://github.com/rjskene/pipeline/commit/6d5a7841ca8dae9b78ac9167f2753a0d7cd5cac0))
* **review:** note WEAK in extract_tdd_verdict verdict-domain docstring ([#640](https://github.com/rjskene/pipeline/issues/640)) ([16bac09](https://github.com/rjskene/pipeline/commit/16bac09e9514c0643de7f6f66a31d40796bb0064))
* **review:** tolerate malformed capture lines instead of zeroing report ([#643](https://github.com/rjskene/pipeline/issues/643)) ([ecaac6a](https://github.com/rjskene/pipeline/commit/ecaac6a4995038ad3288709ed21381b43f39712a))
* **review:** use ts_end for orchestrator record_key so per-session deltas get distinct idempotency keys ([#662](https://github.com/rjskene/pipeline/issues/662)) ([9cd7b2e](https://github.com/rjskene/pipeline/commit/9cd7b2e3fc2f029930002bc10648433789474c02))
* **run-queue:** add executor_finished_terminal reap for workers lingering past pr-open ([c7fef90](https://github.com/rjskene/pipeline/commit/c7fef90d9dffbf603eecb289fc06f7a51e1f50c9))
* **run-queue:** clarify the misleading "approved-manual-merge" outcome token ([f057325](https://github.com/rjskene/pipeline/commit/f0573259cd291cb1a349c4287c74fa0e41b86cd6))
* **run-queue:** emit verdict-neutral manual-merge-required token with gate reason ([986c18d](https://github.com/rjskene/pipeline/commit/986c18d65127a10a07067c8f493dd357114aed5e))
* **run-queue:** gate agent-stalled on tmux-pane forward progress, not CPU alone ([#641](https://github.com/rjskene/pipeline/issues/641)) ([9e6e40f](https://github.com/rjskene/pipeline/commit/9e6e40fdfb03a090622395d1c0e469f6d0dc1c7f))
* **run-queue:** kill worker process group on reap + mode-aware terminal predicate ([#666](https://github.com/rjskene/pipeline/issues/666)) ([e99a68c](https://github.com/rjskene/pipeline/commit/e99a68c9e5a1f4517bd01fdf1f514732a50d828a))
* **run-queue:** kill worker process group on reap so queue-complete implies no orphans ([#666](https://github.com/rjskene/pipeline/issues/666)) ([9bd8280](https://github.com/rjskene/pipeline/commit/9bd82804a1149744f23d2c0b8c80c0fbcfaae312))
* **run-queue:** make executor reap mode-aware so eval queues don't reap on pre-existing pr-open ([#666](https://github.com/rjskene/pipeline/issues/666)) ([112eac8](https://github.com/rjskene/pipeline/commit/112eac89d6805bf5c255f651406d42428c81084c))
* **run-queue:** stall detection is CPU-only — false-positives on API-bound executors/evaluators (gate on forward progress instead) ([fb73785](https://github.com/rjskene/pipeline/commit/fb73785b98b65b7e747babdd8e1f2300d991de2c))

## [0.20.4](https://github.com/rjskene/pipeline/compare/v0.20.3...v0.20.4) (2026-05-30)


### Features

* **fullsend:** execute slate wave-by-wave with inter-wave pull and emit-edges-sourced scoped halt ([#626](https://github.com/rjskene/pipeline/issues/626)) ([26720d9](https://github.com/rjskene/pipeline/commit/26720d91d7da43a5e1ce1a8466e2b3f403525a56))
* **plan-waves:** add additive --emit-edges mode + per-wave/inter-wave-pull doc contracts ([#626](https://github.com/rjskene/pipeline/issues/626)) ([632f16f](https://github.com/rjskene/pipeline/commit/632f16fa5f2de70a5e62fd07f07686059e02e42b))


### Bug Fixes

* **execute-issue-plan:** add hard terminal exit after pr-open to stop post-PR lingering ([#631](https://github.com/rjskene/pipeline/issues/631)) ([63cc50a](https://github.com/rjskene/pipeline/commit/63cc50aa4c6c98f1ed5dab013cdf58f71c9b5614))
* **execute-issue-plan:** agent lingers ~13min after PR creation, holding worktree + queue slot ([0c50a87](https://github.com/rjskene/pipeline/commit/0c50a8715f5522512f826431afb9e189e8d3522d))
* **fullsend:** enforce wave-by-wave execution so blocked issues branch only after blockers merge ([20ad0a1](https://github.com/rjskene/pipeline/commit/20ad0a15f74d721fc048d5a03ae874c442027e69))
* **metrics-snapshot:** export PIPELINE_REPO so sibling extractors don't degrade to null ([46b31ba](https://github.com/rjskene/pipeline/commit/46b31bad5a24fb669a77c45e9d5fc3d2ca294437))
* **metrics-snapshot:** export PIPELINE_REPO so sibling extractors don't degrade to null ([91002fd](https://github.com/rjskene/pipeline/commit/91002fd053458829f65942f53bd06821151142b7)), closes [#638](https://github.com/rjskene/pipeline/issues/638)
* **run-queue:** scope errexit off in the poll loop + diagnose abnormal exits, silence false-fire on benign exits ([#630](https://github.com/rjskene/pipeline/issues/630)) ([06d1552](https://github.com/rjskene/pipeline/commit/06d1552c0b852f8bfe623cb60312b304ee9a52de))
* **run-queue:** set -e in poll loop kills the monitor on a transient gh/tmux non-zero while agents still run ([0ffd621](https://github.com/rjskene/pipeline/commit/0ffd621646860e1a38957a6abc6e7506f8dfd440))

## [0.20.3](https://github.com/rjskene/pipeline/compare/v0.20.2...v0.20.3) (2026-05-29)


### Features

* add /pipeline:init to bootstrap the plugin in new (non-subtree) projects ([68c0c3b](https://github.com/rjskene/pipeline/commit/68c0c3b96133cfd1783428c9fad4a9fb205bb44a))
* **doctor:** warn when dogfood local-marketplace install is enabled but not the resolved plugin root ([#625](https://github.com/rjskene/pipeline/issues/625)) ([24c47fc](https://github.com/rjskene/pipeline/commit/24c47fc54383a66a27e724614cefa449d8d14577))
* **doctor:** warn when dogfood local-marketplace symlink is missing or stale ([#624](https://github.com/rjskene/pipeline/issues/624)) ([df7df91](https://github.com/rjskene/pipeline/commit/df7df9118acc2e55175ff0b666fbf68c5ae7a8cf))
* **dogfood:** heal symlink on UserPromptSubmit, not just SessionStart ([#624](https://github.com/rjskene/pipeline/issues/624)) ([45730b0](https://github.com/rjskene/pipeline/commit/45730b0ef825e6ac7bd74c0022d8c90ffa82678f))
* **dogfood:** register UserPromptSubmit symlink-heal hook ([#624](https://github.com/rjskene/pipeline/issues/624)) ([6078ee2](https://github.com/rjskene/pipeline/commit/6078ee27db8c99bfc1003e4932abd92229663c6c))
* **init:** add /pipeline:init command skill ([37da6e6](https://github.com/rjskene/pipeline/commit/37da6e69762e91d31b9618ac4ab254da6f0fa340))
* **init:** add init.sh bootstrap (preflight, config, labels, doctor tail) ([642096e](https://github.com/rjskene/pipeline/commit/642096ed1ceee2e521bb2ecb0ebe17f3b911c25b))


### Bug Fixes

* evaluation fixes for [#621](https://github.com/rjskene/pipeline/issues/621) — allowlist pipeline:init in namespace test ([3ea90e0](https://github.com/rjskene/pipeline/commit/3ea90e0223c24088ea89cbe7bebaa902120c1aae))
* **general:** _resolve-plugin-root.sh prefers published cache over local-marketplace symlink in dogfood sessions (orchestrator runs stale scripts) ([32e7d5c](https://github.com/rjskene/pipeline/commit/32e7d5cc9313cdb6143d0632511cb4d5e23228fa))
* **general:** Dogfood live-update symlink not durable mid-session (/remote-control wipes cache dir; heal only at SessionStart) ([c74300d](https://github.com/rjskene/pipeline/commit/c74300de463e80c38de1c1a1696761174640c4ff))
* **resolve-plugin-root:** prefer enabled local-marketplace install over published cache copy ([#625](https://github.com/rjskene/pipeline/issues/625)) ([354e9ff](https://github.com/rjskene/pipeline/commit/354e9ff7f2b02ec6eaa0c42da3cf74b947d11f8c))

## [0.20.2](https://github.com/rjskene/pipeline/compare/v0.20.1...v0.20.2) (2026-05-29)


### Features

* **dogfood:** add dev/hooks/dogfood-refresh.sh for SessionStart+manual refresh ([0745aa6](https://github.com/rjskene/pipeline/commit/0745aa6bd1d371c11ea27d4d0cf5979300c007b4))
* **dogfood:** add setup-dogfood-local + mode-swap scripts ([d88a4d5](https://github.com/rjskene/pipeline/commit/d88a4d559a427337fc50e6ce06b53eeb63233d56))
* **dogfood:** add symlink-swap helper ([#618](https://github.com/rjskene/pipeline/issues/618)) ([21f526e](https://github.com/rjskene/pipeline/commit/21f526ecfadb70ebfe9b8081fc35f3e2dc1ea112))
* **dogfood:** call symlink-swap after refresh merge ([#618](https://github.com/rjskene/pipeline/issues/618)) ([3d1b0aa](https://github.com/rjskene/pipeline/commit/3d1b0aa7bc58522008855ba43eba785e29356216))
* **dogfood:** local file:// marketplace + auto-refresh hook ([2df0099](https://github.com/rjskene/pipeline/commit/2df0099b3f654cdd8aafe7e5b2dff71b4057c41e))
* **dogfood:** register SessionStart auto-refresh hook in .claude/settings.json ([000214b](https://github.com/rjskene/pipeline/commit/000214bd4797f1bd517df38a895adb93570899f5))
* **dogfood:** symlink-swap installPath so `git pull` actually = live update ([202f8a5](https://github.com/rjskene/pipeline/commit/202f8a59fe6e53bd21bf6520062b590b4c1c6231))


### Bug Fixes

* **dogfood:** drop bare /pipeline:* substring from setup script comment ([e0181fb](https://github.com/rjskene/pipeline/commit/e0181fb001de34589162311c212f4f4211386cae))
* **dogfood:** scope setup-dogfood-local.sh scrub to current repo's projectPath ([c4ca866](https://github.com/rjskene/pipeline/commit/c4ca866f6e3bbcbaa7e958faad1d19650905f00e))
* **dogfood:** scope setup-dogfood-local.sh scrub to current repo's projectPath ([352559e](https://github.com/rjskene/pipeline/commit/352559e9d9f45147c3c3cd9675aa2c5b2a05883f)), closes [#615](https://github.com/rjskene/pipeline/issues/615)
* **dogfood:** setup-dogfood-local.sh writes invalid source.source="local" — Claude Code accepts "file" ([675a0e6](https://github.com/rjskene/pipeline/commit/675a0e6ad3d5ccbb596405a3bcb9cf0bc28a926d))
* **dogfood:** write source.source="file" so Claude Code accepts the marketplace entry ([e8ec264](https://github.com/rjskene/pipeline/commit/e8ec264800312c86bbfce252b5a17f3960a3b67f)), closes [#617](https://github.com/rjskene/pipeline/issues/617)
* **review:** redirect dogfood-refresh to main repo when invoked from a worktree ([f622947](https://github.com/rjskene/pipeline/commit/f622947a03c981f357a4f9858e915fc4dffff3e4))

## [0.20.0-rc.3](https://github.com/rjskene/pipeline/compare/v0.19.0-rc.3...v0.20.0-rc.3) (2026-05-28)


### ⚠ BREAKING CHANGES

* **spawn-claude:** PIPELINE_EVAL_ISOLATION=container removed; web-eval is inline-only. PIPELINE_EVAL_CLASSIFIER, PIPELINE_CONTAINER_SKILLS, PIPELINE_EVAL_CONTAINERS, and PIPELINE_EVAL_CONTAINER_<MODE>_* are no longer read. Operators previously opting into container dispatch should remove these vars from pipeline.config.

### Features

* **compliance-audit:** retroactive TDD-compliance backfill wrapper ([5a64f66](https://github.com/rjskene/pipeline/commit/5a64f66444c39fe6f2720c36a917f6913046a0bf)), closes [#575](https://github.com/rjskene/pipeline/issues/575)
* **compliance-audit:** retroactive TDD-compliance verdict over recent merged PRs (dogfood batch) ([73da95a](https://github.com/rjskene/pipeline/commit/73da95ab104c138049f02780b0faad4883968577))
* **dynamic-effort:** record requested model in gated runs.log write ([c410240](https://github.com/rjskene/pipeline/commit/c410240201df02a2519637c9713630f864e79479))
* **late-error-report:** implement scripts/late-error-report.sh ([#574](https://github.com/rjskene/pipeline/issues/574)) ([f052b91](https://github.com/rjskene/pipeline/commit/f052b91c5758ef93b9ffd1ac9e3e2fbc2a4e8114))
* **late-errors:** late-error measurement report — categorize merged-PR eval findings by earliest-detectable stage ([72128b9](https://github.com/rjskene/pipeline/commit/72128b99f7a3ec2326681fee72a38253b1647e0f))
* **mock-web-eval:** add 'Clear all' button markup to list section ([506eccd](https://github.com/rjskene/pipeline/commit/506eccd55515b4005ace36bcbeeeb789a5a78713))
* **mock-web-eval:** add 'Clear all' button to list section that removes all items ([526ce71](https://github.com/rjskene/pipeline/commit/526ce715b1b8157755bdc9868252a014651b6030))
* **mock-web-eval:** wire 'Clear all' handler to empty #item-list ([8973bf3](https://github.com/rjskene/pipeline/commit/8973bf39bfb099e725344420289dddf7e79d3709))
* **self-improvement:** daily metrics-snapshot time-series + host cron ([5fe2f00](https://github.com/rjskene/pipeline/commit/5fe2f00fca590471a907f3b1671519d480e00443))
* **self-improvement:** daily metrics-snapshot time-series + host cron ([53f1cd5](https://github.com/rjskene/pipeline/commit/53f1cd54ab65e6439c244d97f3a607eaf9273c92)), closes [#576](https://github.com/rjskene/pipeline/issues/576)
* **spawn-claude:** record requested model on gated runs.log write ([f9a28ff](https://github.com/rjskene/pipeline/commit/f9a28fff3605b5c6eb883e10c03994c55a81c679))


### Bug Fixes

* **review:** drop classifier from spawned-agent enumeration ([98e0f06](https://github.com/rjskene/pipeline/commit/98e0f0691d3b89cedb643c851ef868fd3516ccc2)), closes [#514](https://github.com/rjskene/pipeline/issues/514)
* **review:** quote fixture-path args and warn on worktree install-cron ([33dec8e](https://github.com/rjskene/pipeline/commit/33dec8e620b58dcb4faba715b5d7287974fe3d74))


### Code Refactoring

* **spawn-claude:** remove container isolation branch ([32f023a](https://github.com/rjskene/pipeline/commit/32f023a58589399ca182f989bb92e583a1fae8e5))

## [0.18.0](https://github.com/rjskene/pipeline/compare/v0.18.0...v0.18.0) (2026-05-26)


### release

* cut v0.4.0 (stable graduation) ([f4db262](https://github.com/rjskene/pipeline/commit/f4db26201d9c1800df99307ed01e55f7b9bd0d37))
* cut v0.4.0-rc.1 (dev channel) ([#130](https://github.com/rjskene/pipeline/issues/130)) ([b0cef7c](https://github.com/rjskene/pipeline/commit/b0cef7c10d9b7c3c93a009240c98952b526aaa06))
* cut v0.4.0-rc.2 (dev channel) ([#153](https://github.com/rjskene/pipeline/issues/153)) ([bbb1dc2](https://github.com/rjskene/pipeline/commit/bbb1dc2b08fdbf4e037477998197e3bc71d12d94))
* cut v0.4.0-rc.3 (dev channel) ([#162](https://github.com/rjskene/pipeline/issues/162)) ([80b64c6](https://github.com/rjskene/pipeline/commit/80b64c6ab3d8b1f04621d958ecf9fe9a04ac3db9))
* cut v0.5.0 (stable graduation from rc.1) ([#185](https://github.com/rjskene/pipeline/issues/185)) ([5500533](https://github.com/rjskene/pipeline/commit/5500533e506c9fc1471fad0b385ebc4727c225eb))
* cut v0.5.0-rc.1 (consumer-install hardening tracker [#178](https://github.com/rjskene/pipeline/issues/178)) ([#183](https://github.com/rjskene/pipeline/issues/183)) ([a30f0e8](https://github.com/rjskene/pipeline/commit/a30f0e83e6598e2966f5721ec5d1671604153bad))
* cut v0.6.0 (stable graduation from rc.1) ([#191](https://github.com/rjskene/pipeline/issues/191)) ([ffba3dd](https://github.com/rjskene/pipeline/commit/ffba3ddea9514734314bf0fd47a643cca9eefb3b))
* cut v0.6.0-rc.1 (consumer_drift drift report for [#187](https://github.com/rjskene/pipeline/issues/187)) ([#189](https://github.com/rjskene/pipeline/issues/189)) ([fc8ac85](https://github.com/rjskene/pipeline/commit/fc8ac854a06655dcf9d69bd5e63ce604f873a22d))
* cut v0.7.0 (stable graduation from rc.1) ([#197](https://github.com/rjskene/pipeline/issues/197)) ([0430feb](https://github.com/rjskene/pipeline/commit/0430febdb899362321df8da0856e700ff649d90d))
* cut v0.7.0-rc.1 ([#195](https://github.com/rjskene/pipeline/issues/195)) ([0fad7c4](https://github.com/rjskene/pipeline/commit/0fad7c41bdbd06c6a5dc7d2f0126b6fca3c8eee3))
* cut v0.7.1 (stable graduation from rc.1) ([#203](https://github.com/rjskene/pipeline/issues/203)) ([b961968](https://github.com/rjskene/pipeline/commit/b961968c3b9e7d22e090911dfffd7e5f0b6cfe2b))
* cut v0.7.1-rc.1 (back-sync workflow fix) ([#201](https://github.com/rjskene/pipeline/issues/201)) ([a3dd742](https://github.com/rjskene/pipeline/commit/a3dd7427035031c90aa61ba5eef3fd7fb18efbbd))
* cut v0.7.2 (stable graduation from rc.1) ([#209](https://github.com/rjskene/pipeline/issues/209)) ([0983504](https://github.com/rjskene/pipeline/commit/098350473b7dc013f32b09deb35d0650164bde7e))
* cut v0.7.2-rc.1 (back-sync regression fix) ([#207](https://github.com/rjskene/pipeline/issues/207)) ([df3246e](https://github.com/rjskene/pipeline/commit/df3246ed6ba44437d0c2b3ccd849c729eea0f4de))
* cut v0.8.0-rc.1 (dev channel) ([#228](https://github.com/rjskene/pipeline/issues/228)) ([4e2ef6f](https://github.com/rjskene/pipeline/commit/4e2ef6f79fd359e27f9dd02a5edb21be74f01c7f))
* cut v0.8.0-rc.4 from staging ([#275](https://github.com/rjskene/pipeline/issues/275)) ([b71d590](https://github.com/rjskene/pipeline/commit/b71d590d2e2f6802c98eb622c8e0b9f3f1dd72eb))
* graduate v0.18.0 to stable ([9c8ff57](https://github.com/rjskene/pipeline/commit/9c8ff570b04cb24e7863bf772696b8f318649564))
* v0.10.0-rc.1 ([#348](https://github.com/rjskene/pipeline/issues/348)) ([f3b12d4](https://github.com/rjskene/pipeline/commit/f3b12d431da7434dfa5031b55063ce479e2a29c7))
* v0.10.0-rc.2 ([#366](https://github.com/rjskene/pipeline/issues/366)) ([724254a](https://github.com/rjskene/pipeline/commit/724254a81d0629636f92b5381a508b3b8d298c82))
* v0.10.0-rc.3 ([#372](https://github.com/rjskene/pipeline/issues/372)) ([6c37159](https://github.com/rjskene/pipeline/commit/6c3715916c5897d4c632dcd0f473331955d0e176))
* v0.14.0-rc.1 (staging → main) ([#448](https://github.com/rjskene/pipeline/issues/448)) ([e572c62](https://github.com/rjskene/pipeline/commit/e572c62d971b365ddd2efff9ca4e8e383079dc27))
* v0.14.0-rc.2 (staging → main) ([#452](https://github.com/rjskene/pipeline/issues/452)) ([ea30748](https://github.com/rjskene/pipeline/commit/ea30748df5643b4c805d9618d24a84ff98c7a5a3))
* v0.14.1-rc.1 (staging → main) ([#466](https://github.com/rjskene/pipeline/issues/466)) ([d9a956a](https://github.com/rjskene/pipeline/commit/d9a956aeb168f27a355456f7c18eb353b0828ddc))
* v0.14.1-rc.2 (staging → main) ([#470](https://github.com/rjskene/pipeline/issues/470)) ([6b2a6c8](https://github.com/rjskene/pipeline/commit/6b2a6c89705d93386e52cfdd06fed53db42322f5))
* v0.14.2 (staging → main) ([#479](https://github.com/rjskene/pipeline/issues/479)) ([48999e1](https://github.com/rjskene/pipeline/commit/48999e11fea6c7c3daa475cdba6d943f34697107))
* v0.14.2-rc.1 (staging → main) ([#477](https://github.com/rjskene/pipeline/issues/477)) ([727b9be](https://github.com/rjskene/pipeline/commit/727b9bec46ac2f99dae1abdad5f87bf45bad461c))
* v0.15.0-rc.1 (staging → main) ([#485](https://github.com/rjskene/pipeline/issues/485)) ([dbfc127](https://github.com/rjskene/pipeline/commit/dbfc127f400439d98afa87c10892735afe951ae4))


### Features

* add 'full send' shortcut for autonomous end-to-end pipeline execution ([#173](https://github.com/rjskene/pipeline/issues/173)) ([85aa8e9](https://github.com/rjskene/pipeline/commit/85aa8e973d4f4bae3b639f7c67430174fb3d7d04))
* add automatic status polling to pipeline queue runner ([#151](https://github.com/rjskene/pipeline/issues/151)) ([7dc9055](https://github.com/rjskene/pipeline/commit/7dc90552e04101ad29d4e57dddbcd81644345fbb))
* add bidirectional subtree drift detection (closes rjskene/claude-pipeline[#1](https://github.com/rjskene/pipeline/issues/1)) ([e0930eb](https://github.com/rjskene/pipeline/commit/e0930eb173455448305538cbe2e70c0b57ea9172))
* add create-issues skill for brainstorming mode ([1941361](https://github.com/rjskene/pipeline/commit/1941361bbed0c2d97282ca520cd522078d3a6744)), closes [#193](https://github.com/rjskene/pipeline/issues/193)
* add dynamic issue injection to queue runner via watch file ([#175](https://github.com/rjskene/pipeline/issues/175)) ([0e6eb84](https://github.com/rjskene/pipeline/commit/0e6eb84d9fffb97e1dadcacd085ac06ceadce42e))
* add orphaned branch pruning to sync-worktrees ([#176](https://github.com/rjskene/pipeline/issues/176)) ([edac7b4](https://github.com/rjskene/pipeline/commit/edac7b425a24bb1aa32814e9513ff9aeb6e544d0))
* add PR base branch verification and retarget script ([5c9a4e7](https://github.com/rjskene/pipeline/commit/5c9a4e7d42e12a4dddffaedd2c2b9d38553e10d2))
* add PR base branch verification and retarget script ([fc1d970](https://github.com/rjskene/pipeline/commit/fc1d970c426fd480c5605222d530798c2abed19d))
* add run_in_background guidance and EVENT lines to pipeline queue runner ([#50](https://github.com/rjskene/pipeline/issues/50)) ([e9846da](https://github.com/rjskene/pipeline/commit/e9846daf2f6b8e88ccb03eae489c169a46b0b536)), closes [#38](https://github.com/rjskene/pipeline/issues/38)
* add unit tests for spawn-claude gate pre-population ([e7043e9](https://github.com/rjskene/pipeline/commit/e7043e96cb3fadbba897ab29dfeb2390c3ea7e80))
* adopt Conventional Commits and release-please automation ([#318](https://github.com/rjskene/pipeline/issues/318)) ([f71fa48](https://github.com/rjskene/pipeline/commit/f71fa4805fe292201a6731ef3f81d92d0f860f92))
* **analyze-issues:** extract --analyze mode as standalone skill + add merged-PR supersession detection ([#447](https://github.com/rjskene/pipeline/issues/447)) ([79d6509](https://github.com/rjskene/pipeline/commit/79d6509eb79796f4d0e6e802dee6a0e3b52ee106))
* **analyze:** /pipeline:run --analyze MVP — duplicate detection + standalone-fits-tracker ([#168](https://github.com/rjskene/pipeline/issues/168)) ([5a2ce81](https://github.com/rjskene/pipeline/commit/5a2ce81f0bad90843a938d8bbc2118c89f0cc5c7))
* **analyze:** missing-label signal — surface issues lacking priority or path classification ([#227](https://github.com/rjskene/pipeline/issues/227)) ([3122d4a](https://github.com/rjskene/pipeline/commit/3122d4ac862a2fbe28cb468de3b3442237eb26d9))
* change auto-status interval default from 5 to 3 minutes ([#228](https://github.com/rjskene/pipeline/issues/228)) ([18eaa62](https://github.com/rjskene/pipeline/commit/18eaa62d46f3abe0f96f2fb48d637da60d698d15))
* **classify-issue:** broaden PATH D gate + add &lt;!-- pipeline:path --&gt; body-marker override ([#354](https://github.com/rjskene/pipeline/issues/354)) ([#355](https://github.com/rjskene/pipeline/issues/355)) ([6c31fac](https://github.com/rjskene/pipeline/commit/6c31fac37f177512f07a8de65800d0b55f90c26b))
* **config:** add PIPELINE_EVAL_ISOLATION + visual-proof vars ([008ee62](https://github.com/rjskene/pipeline/commit/008ee62c37742e2449ca06d9884d39dc79474711))
* **consumer-install:** /pipeline:doctor + --fix labels — non-mutating validator + label-seeding automation ([#148](https://github.com/rjskene/pipeline/issues/148)) ([120640b](https://github.com/rjskene/pipeline/commit/120640bfe30b8a1a902b6d7a674e931d80afad74))
* **consumer-install:** post-migration CLAUDE.md cleanup — advisory report + generated patch ([#149](https://github.com/rjskene/pipeline/issues/149)) ([166fea8](https://github.com/rjskene/pipeline/commit/166fea8ea14a7b96d5704e98741124c4c9ae92c5))
* **consumer-install:** promote settings.json cleanup from advisory-only to advisory + patch ([#150](https://github.com/rjskene/pipeline/issues/150)) ([15a2ea0](https://github.com/rjskene/pipeline/commit/15a2ea07fac662483476af1d8c5fd6c9cf98b936))
* **create-issues:** auto-detect grouping with existing trackers or propose new tracker on new-issue creation ([#158](https://github.com/rjskene/pipeline/issues/158)) ([9c35a0b](https://github.com/rjskene/pipeline/commit/9c35a0bef8ffdc2c862cbd95f7d67bb8d3edeac7))
* **create-issues:** compact list preview + single batch confirmation ([#317](https://github.com/rjskene/pipeline/issues/317)) ([5e67cb0](https://github.com/rjskene/pipeline/commit/5e67cb04842c9afad2ff7deec8c2b64be40cdf0f)), closes [#316](https://github.com/rjskene/pipeline/issues/316)
* **dev-install:** auto-back-sync release commits to staging — eliminates dual-clone install ritual ([#167](https://github.com/rjskene/pipeline/issues/167)) ([b08a99a](https://github.com/rjskene/pipeline/commit/b08a99af6030a5ab08c9a76ffe061f9b585d728f))
* **docs:** system foundation — docs/process-maps.md (new) + classify-issue SKILL (PATH owner) ([#401](https://github.com/rjskene/pipeline/issues/401)) ([e7376c3](https://github.com/rjskene/pipeline/commit/e7376c3c1a1460243461145223ae3ccd0932e975))
* **doctor:** detect residual pipeline state in consumer .claude/ and CLAUDE.md (mixing with prior install) ([#180](https://github.com/rjskene/pipeline/issues/180)) ([fabf62e](https://github.com/rjskene/pipeline/commit/fabf62eeed32fac25a8bfab5706b3d72779c014f))
* **doctor:** new check container_assets_unwired — conditional contract via marker-env triangle ([#328](https://github.com/rjskene/pipeline/issues/328)) ([010e7c2](https://github.com/rjskene/pipeline/commit/010e7c283ed7cb1f31121a0ebd38371e657ae89d))
* **doctor:** per-file drift report for preserved consumer .claude/ files vs plugin-shipped ([#188](https://github.com/rjskene/pipeline/issues/188)) ([ef6ea0e](https://github.com/rjskene/pipeline/commit/ef6ea0ee751e1d21d9a9bd84f91c1a21754eb98b))
* **dogfood:** opt-in local-working-tree CLAUDE_PLUGIN_ROOT override — staging fixes shouldn't need RC cut + reinstall to reach dogfood subshells ([#387](https://github.com/rjskene/pipeline/issues/387)) ([84ee87e](https://github.com/rjskene/pipeline/commit/84ee87e661a7adb9dd139a9da457848bb7150a4b))
* **eval:** pivot screenshot attachment from release-asset to in-branch git commit ([#272](https://github.com/rjskene/pipeline/issues/272)) ([2d9fd2e](https://github.com/rjskene/pipeline/commit/2d9fd2e0680be94f260fa8f6c7450506ea9c211e))
* **evaluate-issue-pr:** add Compliance Audit sub-block — TDD artifact check (red→green git signature) ([#432](https://github.com/rjskene/pipeline/issues/432)) ([5765763](https://github.com/rjskene/pipeline/commit/576576316526eabb9d7980070f14a3026b5ec766))
* **evaluate-issue-pr:** add post-merge screenshot URL rewrite helper ([56eaa66](https://github.com/rjskene/pipeline/commit/56eaa66fc4d4de9a74797c5e0fe2bd5046663b48))
* **evaluate-issue-pr:** auto-apply manual-merge label on block-* skip ([#489](https://github.com/rjskene/pipeline/issues/489)) ([6116835](https://github.com/rjskene/pipeline/commit/6116835bbc494aa92efc68e0e2a3b3d29cbb6f0c))
* **evaluator-dispatch:** default browser-eval evaluator to inline Agent dispatch; container path retained behind PIPELINE_EVAL_ISOLATION opt-in ([0c7a27c](https://github.com/rjskene/pipeline/commit/0c7a27c29a95091288d6b80b5a36e60dbddda503))
* **execute-issue-plan:** detect CI-blocking markers in PR titles and commit subjects ([#109](https://github.com/rjskene/pipeline/issues/109)) ([b0c5176](https://github.com/rjskene/pipeline/commit/b0c5176d17be384243a9996d94f653871d9ed3dd))
* **execute-issue-pr:** CI-fix loop — re-dispatch executor on CI failure with bounded retry budget ([#113](https://github.com/rjskene/pipeline/issues/113)) ([2eb1cf9](https://github.com/rjskene/pipeline/commit/2eb1cf90bb74b932c11b7599a638f78820283bfb)), closes [#52](https://github.com/rjskene/pipeline/issues/52)
* extend review-logs.sh with subagent activity view ([f8d4ef9](https://github.com/rjskene/pipeline/commit/f8d4ef98ca7a259b58c09b8d073513e0f40480eb))
* extract reusable pipeline harness into .claude-pipeline/ ([#120](https://github.com/rjskene/pipeline/issues/120)) ([dd0c30d](https://github.com/rjskene/pipeline/commit/dd0c30d9f6c0bad14f93dcac18c0911717aad60d))
* **fullsend:** event-driven queue monitoring — stall detection + Monitor-based orchestrator wakes ([#446](https://github.com/rjskene/pipeline/issues/446)) ([b54832d](https://github.com/rjskene/pipeline/commit/b54832dfd70387b5b12513a07fb636dd9cb5345e))
* **general:** surface per-file reference report + drift-tier classification on every run ([#194](https://github.com/rjskene/pipeline/issues/194)) ([3ffdc9f](https://github.com/rjskene/pipeline/commit/3ffdc9f81a16a27d013d135958c8a3a64268e719))
* **harness-isolation:** write-nothing-to-consumer-.claude/ CI guard ([#87](https://github.com/rjskene/pipeline/issues/87)) ([fc53a6a](https://github.com/rjskene/pipeline/commit/fc53a6a33331a902b27db657ba038a6c053a0078))
* **hooks:** register log-tool-use.sh as PostToolUse hook with unified TSV format ([3b17a4a](https://github.com/rjskene/pipeline/commit/3b17a4a0798c1e748d6a9c83e088c9021e78b303))
* **hooks:** restrict_paths.py — fail-open with diagnostic, skip env-var literals in command text ([#389](https://github.com/rjskene/pipeline/issues/389)) ([fdfc424](https://github.com/rjskene/pipeline/commit/fdfc4240b5976aa02dd68b039c15b18da2907889))
* **hotfix:** add /pipeline:hotfix emergency-lane skill — in-session worktree fix bypassing lifecycle gates ([#385](https://github.com/rjskene/pipeline/issues/385)) ([c507250](https://github.com/rjskene/pipeline/commit/c50725084f54371c8da63a5b4b5840c591b0ae5a))
* increase default MAX_AGENTS from 2 to 3 ([#149](https://github.com/rjskene/pipeline/issues/149)) ([8952a3b](https://github.com/rjskene/pipeline/commit/8952a3b495e1debfcc81133fc23d776c1a3e1a22)), closes [#140](https://github.com/rjskene/pipeline/issues/140)
* **mcp:** label-gated Playwright MCP attachment for spawned agents ([#481](https://github.com/rjskene/pipeline/issues/481)) ([b673e7c](https://github.com/rjskene/pipeline/commit/b673e7c0aead2bb4b09713d076c09f5332b28421))
* **merge:** pre-merge pairwise file overlap detection for batch merges ([#451](https://github.com/rjskene/pipeline/issues/451)) ([1572f07](https://github.com/rjskene/pipeline/commit/1572f0757c98c181d66b2ddb906c9fd79822d420))
* **mock-web-eval:** add Clear button to echo section that resets input + output ([14924b4](https://github.com/rjskene/pipeline/commit/14924b455243ea0e8ea1b00cb480fc1212d4571f))
* **mock-web-eval:** add Clear button to echo section that resets input and output ([7ee2abb](https://github.com/rjskene/pipeline/commit/7ee2abb94d544604b00fa81d5756e7ca8b8c5dd6))
* **mock-web-eval:** add counter Reset button wired to zero the counter ([62bb856](https://github.com/rjskene/pipeline/commit/62bb856a97cecc5208c910a28f0bd2a0e5315ae7))
* **mock-web-eval:** attach Playwright screenshots to PR eval comments ([#266](https://github.com/rjskene/pipeline/issues/266)) ([5b19b71](https://github.com/rjskene/pipeline/commit/5b19b71e8358adc67d46779a17d72baae163e645)), closes [#264](https://github.com/rjskene/pipeline/issues/264)
* **mock-web-eval:** classifier + pipeline.config wiring + tests ([#235](https://github.com/rjskene/pipeline/issues/235)) ([8fe9b93](https://github.com/rjskene/pipeline/commit/8fe9b9342c5706e06ad3f22a7a1f6508650a5d1f)), closes [#231](https://github.com/rjskene/pipeline/issues/231)
* **mock-web-eval:** end-to-end dogfood demo PR with visible Playwright evidence ([#236](https://github.com/rjskene/pipeline/issues/236)) ([e863997](https://github.com/rjskene/pipeline/commit/e863997999bddd2a005fadcd209861031eb01212))
* **mock-web-eval:** mock web app + Dockerfile + compose surface ([#234](https://github.com/rjskene/pipeline/issues/234)) ([86917f3](https://github.com/rjskene/pipeline/commit/86917f33a69ee49f629b61736bd534f038a87acb))
* **mock-web:** add a footer with build-timestamp display ([#256](https://github.com/rjskene/pipeline/issues/256)) ([f5400af](https://github.com/rjskene/pipeline/commit/f5400afe6c70e9c6b26816f211afbbb50886f2a8))
* **mock-web:** add counter section with increment/decrement buttons ([#251](https://github.com/rjskene/pipeline/issues/251)) ([827534a](https://github.com/rjskene/pipeline/commit/827534ae4a4fc407f86fc93d588778c9a1f300e5))
* **mock-web:** set page background to soft yellow ([#274](https://github.com/rjskene/pipeline/issues/274)) ([12c4de4](https://github.com/rjskene/pipeline/commit/12c4de4f44ebd08fd10dbc821beb58060e84bae3))
* **mock-web:** style h1 with brand blue ([#268](https://github.com/rjskene/pipeline/issues/268)) ([c9a386c](https://github.com/rjskene/pipeline/commit/c9a386c5c03093f4b47cf2b81d335c5555852bbc)), closes [#267](https://github.com/rjskene/pipeline/issues/267)
* native support for consumer-defined containerized PR evaluation (web-eval-style) ([#226](https://github.com/rjskene/pipeline/issues/226)) ([9d3146f](https://github.com/rjskene/pipeline/commit/9d3146f86d6f679b91f2e20a75b2c6192c593551))
* **observability:** gate plugin log writes on PIPELINE_LOGS_ENABLED (default off) ([#324](https://github.com/rjskene/pipeline/issues/324)) ([fcbdd4f](https://github.com/rjskene/pipeline/commit/fcbdd4ff0723a2916d671f67ac9cb73a1397a157))
* **orchestrator:** ingest issue/comment attachments into local scratch dir so agents can read screenshots ([#331](https://github.com/rjskene/pipeline/issues/331)) ([c320082](https://github.com/rjskene/pipeline/commit/c320082e602667d03f3325d85bd1246be0ba03fa))
* **parse-tracker-children:** add --fallback-mentions scan mode ([4280c83](https://github.com/rjskene/pipeline/commit/4280c8388c68311dd28f2706be3e3ed28adf3534))
* **path-d:** lightweight inline TDD path for quick-fix issues ([#346](https://github.com/rjskene/pipeline/issues/346)) ([c969327](https://github.com/rjskene/pipeline/commit/c96932779fb1d99018578bc03d781431b856beee))
* pipeline batch — email, documents, UI, and pipeline tooling ([96bcf1c](https://github.com/rjskene/pipeline/commit/96bcf1c5dfbb53a870a70cf6ab076484678623a5))
* **pipeline:** add audit-superpowers.sh for cross-referencing DISPATCH claims ([e297c3f](https://github.com/rjskene/pipeline/commit/e297c3f574bb0281611a6ba3d34cf629cb0d1371))
* **pipeline:** add brainstorm label to surface non-actionable discussion issues ([#127](https://github.com/rjskene/pipeline/issues/127)) ([be152a5](https://github.com/rjskene/pipeline/commit/be152a584d72efb8bca60cdab8e9ed6124cd46f8)), closes [#28](https://github.com/rjskene/pipeline/issues/28)
* **pipeline:** add interactive subtree drift resolution with auto-reinstall ([2e8bdb2](https://github.com/rjskene/pipeline/commit/2e8bdb2f2e61d089b0cef519e442a1ce8f51b8e5))
* **pipeline:** add stale skill pruning to install.sh ([4f7ebd5](https://github.com/rjskene/pipeline/commit/4f7ebd5fe4a8601ae0478390b91c3699cffce3e2))
* **pipeline:** add superpowers audit section and SP column to review-logs.sh ([c8a7512](https://github.com/rjskene/pipeline/commit/c8a7512c43fd48e10b3ea3892a118d03574ba20c))
* **pipeline:** add superpowers usage signals to skill templates ([#60](https://github.com/rjskene/pipeline/issues/60)) ([b922d10](https://github.com/rjskene/pipeline/commit/b922d1003fe218f46efa6c5a15474d053e84a73e))
* **pipeline:** audit instrumentation + on-demand review tool ([#334](https://github.com/rjskene/pipeline/issues/334)) ([4eb35c1](https://github.com/rjskene/pipeline/commit/4eb35c15812ba1c3deef86b4590691b2ae7619df))
* **pipeline:** full send pre-thinks priority + parallel-vs-serial ordering before firing classify/plan ([#126](https://github.com/rjskene/pipeline/issues/126)) ([6624d56](https://github.com/rjskene/pipeline/commit/6624d5606ffeb360e9c18dec7cf45ce4c7bbb28c))
* **pipeline:** honor current branch as worktree base + warn on next-major-release mismatch ([#283](https://github.com/rjskene/pipeline/issues/283)) ([ee92515](https://github.com/rjskene/pipeline/commit/ee92515fb0486947dfabfcb2ac043f415c7c7f90)), closes [#278](https://github.com/rjskene/pipeline/issues/278)
* **pipeline:** interactive subtree drift resolution with auto-reinstall ([fcf93e4](https://github.com/rjskene/pipeline/commit/fcf93e4cd6c8d8382aa0e80a5330405376e895b8))
* **pipeline:** label-driven 3-path execution (TDD / trivial / SDD) ([#331](https://github.com/rjskene/pipeline/issues/331)) ([14cd181](https://github.com/rjskene/pipeline/commit/14cd181ce048adf50e1ed2c87a8371ddb4b6a111))
* **pipeline:** make tmux session name configurable via PIPELINE_TMUX_SESSION ([#64](https://github.com/rjskene/pipeline/issues/64)) ([030452d](https://github.com/rjskene/pipeline/commit/030452dbc02d52d7529208c9c2a3c20124e2c089))
* **pipeline:** orchestrator awareness of release-please PRs (autorelease: pending) ([#112](https://github.com/rjskene/pipeline/issues/112)) ([03de881](https://github.com/rjskene/pipeline/commit/03de881664856d1db8fbb7fa56b6bd9c7418866b)), closes [#51](https://github.com/rjskene/pipeline/issues/51)
* **pipeline:** Stop-hook enforces CI-wait on PR eval ([#114](https://github.com/rjskene/pipeline/issues/114)) ([5bd9cca](https://github.com/rjskene/pipeline/commit/5bd9ccac7e9e7171bfd19406357335c6ca1489b6))
* **pipeline:** wire PATH enforcement chain — classify → label → plan → execute with TDD + code review ([#286](https://github.com/rjskene/pipeline/issues/286)) ([8239b33](https://github.com/rjskene/pipeline/commit/8239b33dfcc39fa1b6a3dabdcd6607e810f126d8))
* **plan-waves:** file-conflict detection uses body substring matches — over-serializes when bodies cross-reference; also wave-plan classify+plan stages unnecessarily ([#388](https://github.com/rjskene/pipeline/issues/388)) ([291bad8](https://github.com/rjskene/pipeline/commit/291bad8250c06c8f69a11ae99d6608495cb1412e))
* **plugin:** add scripts/migrate-from-subtree.sh for existing consumers ([#83](https://github.com/rjskene/pipeline/issues/83)) ([c7ef9e8](https://github.com/rjskene/pipeline/commit/c7ef9e837f404e956083b13cfd6387d587d2d80b))
* **plugin:** migrate hooks to plugin manifest (enforce-base-branch, restrict_paths, log-tool-use, log_subagent, block_deletions, enforce-path-c-delegation) ([#82](https://github.com/rjskene/pipeline/issues/82)) ([57fb847](https://github.com/rjskene/pipeline/commit/57fb847ca567b6a5231fe1f9a1f8d879f8dcd89d))
* **plugin:** publish marketplace.json so users can install via /plugin marketplace add + /plugin install ([#84](https://github.com/rjskene/pipeline/issues/84)) ([400e52a](https://github.com/rjskene/pipeline/commit/400e52ab8dc34e34ba75ab1a5f2b6ab3bce709dc))
* **plugin:** register slash commands via plugin auto-discovery (drop .template suffix) ([#94](https://github.com/rjskene/pipeline/issues/94)) ([e2e074b](https://github.com/rjskene/pipeline/commit/e2e074ba2338382da3012b68b058af7a178b6272))
* **plugin:** runtime config loader for pipeline.config + SKILL.md.template prose rewrite ([#78](https://github.com/rjskene/pipeline/issues/78)) ([5357b51](https://github.com/rjskene/pipeline/commit/5357b51522c52098516624cc963f628457d47055))
* **plugin:** scaffold Claude Code plugin manifest + namespace slash-commands under pipeline: ([#75](https://github.com/rjskene/pipeline/issues/75)) ([c08f781](https://github.com/rjskene/pipeline/commit/c08f7814da574bbe304f7507a91d640b6bf1beee))
* pre-populate skill-gate state in spawn-claude.sh.template ([82b104b](https://github.com/rjskene/pipeline/commit/82b104b874f57dbf6f60f5254564cff540d37652))
* register subagent hook and add upstream mirrors + docs ([5c1d74d](https://github.com/rjskene/pipeline/commit/5c1d74d527469736d7948087721be3e05fa1d41f))
* **release:** catch up main — release-please integration, conventional PR titles, CI gates ([edd50d2](https://github.com/rjskene/pipeline/commit/edd50d2cc7f7faba6387ba62c14766cd16821379))
* **release:** flip skill auto-merge commands to merge-commits ([13c8994](https://github.com/rjskene/pipeline/commit/13c899482fe9177f37fe2291f6209da8463f0f69))
* **release:** install release-please workflow + config (closes [#104](https://github.com/rjskene/pipeline/issues/104)) ([#106](https://github.com/rjskene/pipeline/issues/106)) ([1f5201b](https://github.com/rjskene/pipeline/commit/1f5201b92c309aa28324b4b6ab8290680638b17e))
* **release:** prerelease channel + dev-release install ([#121](https://github.com/rjskene/pipeline/issues/121)) ([e1db4bd](https://github.com/rjskene/pipeline/commit/e1db4bdef09b65b9b7428d73faa964662525d751)), closes [#120](https://github.com/rjskene/pipeline/issues/120)
* **release:** switch to merge commits to preserve per-PR CHANGELOG entries ([3ccf15c](https://github.com/rjskene/pipeline/commit/3ccf15c1c7884869e05e09bfc44a823576326c1d))
* remove auto-merge from execute-issue skill ([#156](https://github.com/rjskene/pipeline/issues/156)) ([90dbf83](https://github.com/rjskene/pipeline/commit/90dbf834c33f26ff5231b709beffde8f4c732067)), closes [#150](https://github.com/rjskene/pipeline/issues/150)
* remove CronCreate dependency from pipeline SKILL.md ([1778f62](https://github.com/rjskene/pipeline/commit/1778f622a380f777ddf63c75ce48c6a09f7df161))
* **run-queue:** add evaluator_finished_terminal predicate ([#489](https://github.com/rjskene/pipeline/issues/489)) ([486fe75](https://github.com/rjskene/pipeline/commit/486fe75fc91cb1787d33ede2209b7d3eabb7f8a8))
* **run-queue:** emit dispatch-inline event with slate-index port broker + migration warning ([36e6799](https://github.com/rjskene/pipeline/commit/36e6799bb9001ca04e02b5a0dd29038df2710461))
* **run:** auto-merge by default when eval Approved + CI green ([#128](https://github.com/rjskene/pipeline/issues/128)) ([488035f](https://github.com/rjskene/pipeline/commit/488035f8a190c8641256f41745b78749061d0321))
* **run:** canonical status table grouped by tracker + scope ([#152](https://github.com/rjskene/pipeline/issues/152)) ([db4a88c](https://github.com/rjskene/pipeline/commit/db4a88ce663c6efcc1bc1598f6eb3d7eeea1f6a8)), closes [#133](https://github.com/rjskene/pipeline/issues/133)
* **run:** promote "full send" magic-string to /pipeline:fullsend slash command ([#161](https://github.com/rjskene/pipeline/issues/161)) ([eea9371](https://github.com/rjskene/pipeline/commit/eea9371b2d962355e050f3857616005767b6a5b0))
* **run:** sort status table by stage_rank above priority ([#434](https://github.com/rjskene/pipeline/issues/434)) ([2160e39](https://github.com/rjskene/pipeline/commit/2160e39cecef14089635768013a51cf2f0c43df0))
* **scripts:** add visual-proof-port-broker.sh ([41da058](https://github.com/rjskene/pipeline/commit/41da058e968b2876e47460492f06416e7b00a8d2))
* **scripts:** add visual-proof-server reaper ([2cd36a2](https://github.com/rjskene/pipeline/commit/2cd36a22d91fe7f539aa008bab6b3074f8888291))
* **scripts:** one-off over-eval measurement — per-PATH plan/eval verbosity vs PR diff size report ([#435](https://github.com/rjskene/pipeline/issues/435)) ([565d452](https://github.com/rjskene/pipeline/commit/565d452dd727843e334218791e70fd17fb887274))
* **self-improve:** outer-loop emits "Suggested issues" section — draft titles + bodies for /pipeline:create-issues ([#225](https://github.com/rjskene/pipeline/issues/225)) ([c044beb](https://github.com/rjskene/pipeline/commit/c044bebc65354a6f31f7f8a4895c3ee1c51e5c42))
* **self-improve:** rebuild MVP audit — interaction lens via subagent ([#217](https://github.com/rjskene/pipeline/issues/217)) ([1589484](https://github.com/rjskene/pipeline/commit/1589484b51335e43700cb4bade44aff1c7fc3229))
* **self-improve:** repo-only audit hook on /pipeline:run — 4-lens inner+outer digest, read-only MVP ([#137](https://github.com/rjskene/pipeline/issues/137)) ([fd01288](https://github.com/rjskene/pipeline/commit/fd01288bcbcd2a3aaf760a4b62073a412827a6e9))
* **spawn-claude:** isolation-gated inline browser-eval dispatch + Playwright-MCP probe ([0a3d71d](https://github.com/rjskene/pipeline/commit/0a3d71d388372dcb4f4fbe03f5ebbbd293bd7617))
* **spawn:** consumer-pluggable container hook for skill execution (e.g. evaluate-issue-pr) ([#327](https://github.com/rjskene/pipeline/issues/327)) ([e8087e9](https://github.com/rjskene/pipeline/commit/e8087e90d72721582009298fc24f16ff62a72c6e))
* **spawn:** migrate from claude -p spawn model to inline Agent-tool dispatch (no CLI, no SDK) ([#159](https://github.com/rjskene/pipeline/issues/159)) ([6c7618d](https://github.com/rjskene/pipeline/commit/6c7618dc230624742f595d4a305c93f3718bc69a))
* **tracker-lifecycle:** auto-close tracker when all child checklist items are closed ([#129](https://github.com/rjskene/pipeline/issues/129)) ([d05452c](https://github.com/rjskene/pipeline/commit/d05452c55a7eff280ad48641eea2590c98e0e6d1))
* **tracker-lifecycle:** introduce tracker label and exclude from pipeline queue ([#124](https://github.com/rjskene/pipeline/issues/124)) ([ab3a1f5](https://github.com/rjskene/pipeline/commit/ab3a1f57a1992d8f0769d990e6e6746d74cbfc12))
* **tracker-lifecycle:** scope-prefix sub-issue titles with shared topic tag ([#125](https://github.com/rjskene/pipeline/issues/125)) ([e69d284](https://github.com/rjskene/pipeline/commit/e69d284d695faf42cd7ce688466e60376af4e22b))
* **verdict:** Extract visual-proof-from-plan sub-skill; invoke from both execute-issue-plan (TDD loop) and evaluate-issue-pr (verdict) ([#482](https://github.com/rjskene/pipeline/issues/482)) ([c8e6d4f](https://github.com/rjskene/pipeline/commit/c8e6d4ff6937d00fe571bf6681ebe7ca73b3e28e))
* warn when --base omitted on non-staging/main branch ([#174](https://github.com/rjskene/pipeline/issues/174)) ([c64a7c1](https://github.com/rjskene/pipeline/commit/c64a7c1eb007225e6c637a91bf0cf0ac0e031497)), closes [#171](https://github.com/rjskene/pipeline/issues/171)


### Bug Fixes

* **_resolve-plugin-root:** lexical sort picks 0.7.2 over 0.8.0-rc.5; needs semver-aware comparator ([#291](https://github.com/rjskene/pipeline/issues/291)) ([62e640a](https://github.com/rjskene/pipeline/commit/62e640aa4ab9f6eefb881988f39986436289ca50))
* add exact Skill tool invocation syntax to pipeline skill templates ([#49](https://github.com/rjskene/pipeline/issues/49)) ([90521c9](https://github.com/rjskene/pipeline/commit/90521c928ca1a8b92cc97390adef81c7e5388afa)), closes [#45](https://github.com/rjskene/pipeline/issues/45)
* add fail-open error handling and worktree guard to gate pre-population ([d24003e](https://github.com/rjskene/pipeline/commit/d24003e14838063d053fe51adb47640ec4ce70cd))
* **analyze:** exclude same-tracker siblings + already-in-rollout from Stage 1 heuristic shortlist ([#221](https://github.com/rjskene/pipeline/issues/221)) ([2a1b80c](https://github.com/rjskene/pipeline/commit/2a1b80c301cc8cd57c540451703a555fbcb73c0c))
* **auto-close-trackers:** fall back to body #NNN scan when ## Rollout sequence missing ([4aa28d9](https://github.com/rjskene/pipeline/commit/4aa28d9b28c2660fffb3a72793501220a6db7242))
* **auto-close-trackers:** trackers without '## Rollout sequence' checklist skipped even when all children closed ([a338f7f](https://github.com/rjskene/pipeline/commit/a338f7fb1acd9d524018a0c0f1f0e0fe391eb865))
* **auto-merge-gate:** silent block-ci when jq is missing — should fail loudly or doctor should check ([#281](https://github.com/rjskene/pipeline/issues/281)) ([2e4ddfb](https://github.com/rjskene/pipeline/commit/2e4ddfbed9882a16e9c708846ad4219083df1bcb))
* **ci:** migrate release-please action to googleapis/release-please-action@v4 ([#440](https://github.com/rjskene/pipeline/issues/440)) ([e53d343](https://github.com/rjskene/pipeline/commit/e53d343842509b30c230178437b66c0841a9407e))
* **classifier:** repoint eval-classifier-invoke.sh resolution to ${CLAUDE_PLUGIN_ROOT} in run-queue.sh + spawn-claude.sh ([#292](https://github.com/rjskene/pipeline/issues/292) family) ([#371](https://github.com/rjskene/pipeline/issues/371)) ([2af9248](https://github.com/rjskene/pipeline/commit/2af9248e27cc07ce7789092aaffb47e536a1f2e8))
* **config:** guard pipeline.config mock-web-eval paths against refactor drift ([#357](https://github.com/rjskene/pipeline/issues/357)) ([be8309f](https://github.com/rjskene/pipeline/commit/be8309f5f8e780e05db3b0a40d62d4a59795229c))
* **create-checkpoint-tag:** _find_main_repo trips on stray pipeline.config inside plugin tree ([#282](https://github.com/rjskene/pipeline/issues/282)) ([9f08041](https://github.com/rjskene/pipeline/commit/9f080411a096ef2c47ff0618d4fa6d5ededfdac2))
* **create-checkpoint-tag:** path math off-by-one breaks dogfood invocation from ./scripts/ ([#245](https://github.com/rjskene/pipeline/issues/245)) ([353141f](https://github.com/rjskene/pipeline/commit/353141f12c48b9067533083ceaa142e0661c6c66))
* **derive-pr-title:** non-canonical conventional-commit types double-prefix to chore(general): instead of normalizing the type and preserving the scope ([c2cdcd7](https://github.com/rjskene/pipeline/commit/c2cdcd7da4ba8a61c41bedd46972e2bd9d670f4d))
* **derive-pr-title:** normalize non-canonical conventional-commit types ([#507](https://github.com/rjskene/pipeline/issues/507)) ([f2288ff](https://github.com/rjskene/pipeline/commit/f2288ff058751c78ac9143f5570249439dfeed78))
* **derive-pr-title:** normalize titles so path-escape substrings don't trip restrict_paths.py on gh pr create ([#363](https://github.com/rjskene/pipeline/issues/363)) ([4362676](https://github.com/rjskene/pipeline/commit/436267623c2b88f4dc13167ee3457a30f48b0ea2))
* **doctor:** claude_md_residual misses dangling .claude/{scripts,hooks,skills}/ refs (detective complement to [#177](https://github.com/rjskene/pipeline/issues/177)) ([#370](https://github.com/rjskene/pipeline/issues/370)) ([3a8688d](https://github.com/rjskene/pipeline/commit/3a8688df83089e2415f048b38ccd9a52f1b40a73))
* **doctor:** filter build artifacts + soften claude_plugin_root warn on self-resolve success ([#222](https://github.com/rjskene/pipeline/issues/222)) ([868f73d](https://github.com/rjskene/pipeline/commit/868f73d4ea1f7c25e32d83e1b399b6c2944e4259))
* **doctor:** path-aware allow-list + recognize consumer-required scripts (don't propose deletion) ([#220](https://github.com/rjskene/pipeline/issues/220)) ([01ae9bd](https://github.com/rjskene/pipeline/commit/01ae9bdc97f9eb1bc98ba20fc8fc68df3136d2b2))
* **dogfood:** consumer .claude/scripts/* silently drifted from plugin rc.2 — doctor missed it ([#258](https://github.com/rjskene/pipeline/issues/258)) ([a8784a6](https://github.com/rjskene/pipeline/commit/a8784a6734fb0dfab72f785ec755f84fe5d8affa)), closes [#252](https://github.com/rjskene/pipeline/issues/252)
* **enforce-base-branch:** PR base escapes to `main` when hook not installed at consumer ([#300](https://github.com/rjskene/pipeline/issues/300)) ([99e956b](https://github.com/rjskene/pipeline/commit/99e956b65e41888d41f936edd48230434dddce6d))
* **evaluate-issue-pr:** autonomous greenlight auto-merge collapses Option A screenshot review window — eval-comment URLs 404 before any human sees them ([c36c381](https://github.com/rjskene/pipeline/commit/c36c381b44eae720eafa11e317458eabe3424797))
* **evaluate-issue-pr:** rewrite screenshot URLs to merge-SHA post auto-merge ([45ff742](https://github.com/rjskene/pipeline/commit/45ff742eed7fc470e6641636df8530f24e8e213d))
* **executor-stall:** bound inner-Claude sentinel-file polls in execute-issue-plan ([#468](https://github.com/rjskene/pipeline/issues/468)) ([ae786fa](https://github.com/rjskene/pipeline/commit/ae786fa120fa863fea3127551e3ef0203c5b856d))
* **executor-stall:** run-queue stall detection samples parent claude PID only, misses subtree wedge ([#469](https://github.com/rjskene/pipeline/issues/469)) ([2d98b8f](https://github.com/rjskene/pipeline/commit/2d98b8f18fdf5dfad0ac13e75d32aaede9e4970a))
* **general:** evaluate-issue-pr screenshots never render in PR comments (relative paths + git commit fails inside container sandbox) ([#483](https://github.com/rjskene/pipeline/issues/483)) ([d8f4abc](https://github.com/rjskene/pipeline/commit/d8f4abcc7d3f310d38424c0e72f1d960383da145))
* **general:** setup-worktree.sh invocation underspecified, breaks run-queue worktree lookup ([#391](https://github.com/rjskene/pipeline/issues/391)) ([4ce5a76](https://github.com/rjskene/pipeline/commit/4ce5a76f1538fa1865bb7b9edb46579d1b752ecc))
* **hooks:** add CLAUDE_PROJECT_DIR fallback, Glob null guard, and header comment ([aef4ef2](https://github.com/rjskene/pipeline/commit/aef4ef267af017c92430a51f284130a482c9ac2e))
* **hooks:** guard log-tool-use.sh against missing jq ([#412](https://github.com/rjskene/pipeline/issues/412)) ([#436](https://github.com/rjskene/pipeline/issues/436)) ([38e6752](https://github.com/rjskene/pipeline/commit/38e6752f386a3c17cba97d3ca90c3f81a6b8226d))
* **hooks:** prevent subagent JSON overwrite on same-second collision ([0536db9](https://github.com/rjskene/pipeline/commit/0536db9830b8472c8bc642aafb870d40450b6e46))
* **hooks:** self-resolve CLAUDE_PLUGIN_ROOT in skill Boot blocks ([#339](https://github.com/rjskene/pipeline/issues/339)) ([#364](https://github.com/rjskene/pipeline/issues/364)) ([13f24a6](https://github.com/rjskene/pipeline/commit/13f24a6ddb9c22864de8a9a096d52d1100dd5ba2))
* **hooks:** sync log-tool-use.sh template + honor .claude/base-branch in enforce-base-branch ([6c11678](https://github.com/rjskene/pipeline/commit/6c116789c07721e7bb35b94eb0a8f2d0e785180e))
* **migrate:** implement --patch settings rewrite logic (currently report-only) ([#224](https://github.com/rjskene/pipeline/issues/224)) ([21b80e6](https://github.com/rjskene/pipeline/commit/21b80e61d5fa5123d09a8c8d89c048af76b7b6bb))
* **migrate:** leaves dangling .claude/scripts/ references in consumer CLAUDE.md ([#182](https://github.com/rjskene/pipeline/issues/182)) ([40736fc](https://github.com/rjskene/pipeline/commit/40736fcfa5c5158cc2f4640464513d69462df544))
* **migrate:** migrate-from-subtree.sh skips unmarked skill/agent duplicates (marker-gate gap) ([#181](https://github.com/rjskene/pipeline/issues/181)) ([09eec21](https://github.com/rjskene/pipeline/commit/09eec215cb63d0cc230598450d02a1dab559eafb))
* **mock-web-eval:** demonstrator broken in dogfood at 3 wiring layers (env-file, --manual-merge, .mcp.json) ([#259](https://github.com/rjskene/pipeline/issues/259)) ([028c255](https://github.com/rjskene/pipeline/commit/028c255a264f1b4264be277d5853b7778f5555a5))
* **mock-web-eval:** env-file write-path and spawn-claude resolution-path disagree ([#280](https://github.com/rjskene/pipeline/issues/280)) ([52ef838](https://github.com/rjskene/pipeline/commit/52ef8381f78f0d0ff514b7e7aee7b66bf34b7ba0))
* **mock-web-eval:** handle GID/UID 1000 collision with node base image ([#239](https://github.com/rjskene/pipeline/issues/239)) ([e446282](https://github.com/rjskene/pipeline/commit/e446282db3b59112f7c340c6222620402d36d043)), closes [#237](https://github.com/rjskene/pipeline/issues/237)
* **mock-web-eval:** plugin slash commands not discoverable inside container ([#242](https://github.com/rjskene/pipeline/issues/242)) ([e8b6f93](https://github.com/rjskene/pipeline/commit/e8b6f9382a1d20d93bb7ebecaad5216b4cf87b1e))
* **mock-web-eval:** regression of [#241](https://github.com/rjskene/pipeline/issues/241) — /pipeline:* slash commands again not discoverable inside container ([fd30837](https://github.com/rjskene/pipeline/commit/fd30837f6b39b9e74fe812c40b1709c90540817f))
* **mock-web-eval:** restore /pipeline:* discoverability inside container ([#505](https://github.com/rjskene/pipeline/issues/505)) ([ed7e6d3](https://github.com/rjskene/pipeline/commit/ed7e6d3927a1ac7646b5e965199e88ce5b8d2544))
* **pipeline:** add CI status gate to evaluate-issue-pr skill ([#215](https://github.com/rjskene/pipeline/issues/215)) ([f9d557c](https://github.com/rjskene/pipeline/commit/f9d557c077764116a074063adb501f6051318dcd))
* **pipeline:** add Skill case to log-tool-use.sh with session ID ([cfcbed4](https://github.com/rjskene/pipeline/commit/cfcbed49d12f74500bd0d22ad0a1eb0dcc4d2275))
* **pipeline:** add verification gate for plan-issue comment posting ([d4bf739](https://github.com/rjskene/pipeline/commit/d4bf739f927c2eb5bce7b12a827e1b03fff999c5)), closes [#88](https://github.com/rjskene/pipeline/issues/88)
* **pipeline:** enforce superpowers skill dispatch — agents claim usage without dispatching ([7db7e45](https://github.com/rjskene/pipeline/commit/7db7e45c4476e2a480ddb77b23350b9c1af89ddb))
* **pipeline:** guard stale skill pruning with .pipeline-managed marker ([74e287f](https://github.com/rjskene/pipeline/commit/74e287fec365df61d6641cb70cfdc65f1f462373))
* **pipeline:** PATH C enforcement hygiene — cache TTL, trivial-target guard, log mtime filter ([#339](https://github.com/rjskene/pipeline/issues/339)) ([ef34b05](https://github.com/rjskene/pipeline/commit/ef34b05d9ec246c543df95eb3d47ef1b87d78afc))
* **pipeline:** plan-issue subagent returns plan body but skips gh issue comment + label-add ([#462](https://github.com/rjskene/pipeline/issues/462)) ([58130a1](https://github.com/rjskene/pipeline/commit/58130a13fa3411a2c8f22ce043181f202bf0ce63))
* **pipeline:** plan-issue verification gate for comment posting ([2267e33](https://github.com/rjskene/pipeline/commit/2267e335b34de350d8d4a66c0c49c573d1e94b44))
* **pipeline:** replace (optional) with (use if available, fallback if not) in superpowers comments ([7a49e63](https://github.com/rjskene/pipeline/commit/7a49e639ef61e800eb2720f36ab932b5cb3cdac5))
* **pipeline:** replace announce-string pattern with explicit Skill() calls — remove skill_gate hook + pipeline-config.json ([0e71f5b](https://github.com/rjskene/pipeline/commit/0e71f5bafdeb1df29e0293fde289213ae6d48d23)), closes [#126](https://github.com/rjskene/pipeline/issues/126)
* **pipeline:** replace commit-counting LOCAL_AHEAD with tree comparison ([eb40ec2](https://github.com/rjskene/pipeline/commit/eb40ec2e3b417733308812d717fc01b8623967b3)), closes [#61](https://github.com/rjskene/pipeline/issues/61)
* **pipeline:** replace freeform superpowers announcements with structured DISPATCH/SKIP evidence model ([e553efa](https://github.com/rjskene/pipeline/commit/e553efa9bbff273e38a74e89c5cc3fd504144fdc))
* **pipeline:** review-audits.sh reads worktree tool-use.log, not main repo ([#344](https://github.com/rjskene/pipeline/issues/344)) ([e65ccc7](https://github.com/rjskene/pipeline/commit/e65ccc7712efd32e7046b6b8a42a6f659676f7eb)), closes [#341](https://github.com/rjskene/pipeline/issues/341)
* **pipeline:** run-queue.sh + spawn-claude.sh print log paths even when PIPELINE_LOGS_ENABLED=false ([#461](https://github.com/rjskene/pipeline/issues/461)) ([7474f67](https://github.com/rjskene/pipeline/commit/7474f6703019bc5c5d7084910258e38c2651385a))
* **pipeline:** spawn-claude.sh macOS compat — absolute paths and script syntax ([#58](https://github.com/rjskene/pipeline/issues/58)) ([5ca0321](https://github.com/rjskene/pipeline/commit/5ca032162204638d5f4844b4087aa3eb1ddba91d)), closes [#48](https://github.com/rjskene/pipeline/issues/48)
* **pipeline:** treat same-second classify+label-bump as fresh in cache check ([#460](https://github.com/rjskene/pipeline/issues/460)) ([682a8da](https://github.com/rjskene/pipeline/commit/682a8dacc1c4e8250f5c143b0c273b824195260e))
* **plan-issue:** skill occasionally drafts plan but fails to post comment to issue ([#123](https://github.com/rjskene/pipeline/issues/123)) ([b9e51b4](https://github.com/rjskene/pipeline/commit/b9e51b408d1c3743825c5a99fd4173a40c7f407f))
* **plan-issue:** tighten skill prose so PATH C agents post their plan instead of returning text for the orchestrator ([#330](https://github.com/rjskene/pipeline/issues/330)) ([ab5267e](https://github.com/rjskene/pipeline/commit/ab5267eb6cdec022b497f624acf393a730478610))
* **plugin:** drop hard superpowers dependency from plugin.json (closes [#102](https://github.com/rjskene/pipeline/issues/102)) ([#103](https://github.com/rjskene/pipeline/issues/103)) ([e15ca5b](https://github.com/rjskene/pipeline/commit/e15ca5b44e7a715e1b78949e38b7a918d2bb2734))
* **plugin:** revert spawn-claude.sh slash to bare /&lt;skill&gt; ([#76](https://github.com/rjskene/pipeline/issues/76)) ([60e2be7](https://github.com/rjskene/pipeline/commit/60e2be7b8229b9689eea7e9cf920c875e275a37c))
* **plugin:** self-resolve CLAUDE_PLUGIN_ROOT when env var is unset in Bash subshells ([#179](https://github.com/rjskene/pipeline/issues/179)) ([35c2b83](https://github.com/rjskene/pipeline/commit/35c2b83bb2b109d9e4cfe125d82dc375fe26fb15))
* queue-status.sh crash kills queue runner on every poll cycle ([707660a](https://github.com/rjskene/pipeline/commit/707660a864fb1a1f30e7d49630ed145a3e882496))
* **queue-status:** recurring 'could not locate consumer repo' error during queue poll ([3ce8d8d](https://github.com/rjskene/pipeline/commit/3ce8d8db76198644b6ebc0f9c9790549088ed8ff))
* **queue-status:** resolve pipeline.config from project root instead of plugin root (same path-math family as [#277](https://github.com/rjskene/pipeline/issues/277)) ([#358](https://github.com/rjskene/pipeline/issues/358)) ([64513d8](https://github.com/rjskene/pipeline/commit/64513d865f8efc84185dcf525a8adc21f43a2ec4))
* **release:** back-sync workflow's -X ours discards release-please version bumps (regression from [#200](https://github.com/rjskene/pipeline/issues/200)) ([#206](https://github.com/rjskene/pipeline/issues/206)) ([c973ce8](https://github.com/rjskene/pipeline/commit/c973ce8cd95fbc6e1701bd375eff7a3f7edfd9e5))
* **release:** eliminate recurring back-sync divergence conflicts on RC cuts (staging→main) ([#200](https://github.com/rjskene/pipeline/issues/200)) ([8df8c92](https://github.com/rjskene/pipeline/commit/8df8c92eb1b757b827de9e9d591ab03b53ceeae2))
* remove skill-gate remnants — spawn template block, gate test, audit script ([a79ba56](https://github.com/rjskene/pipeline/commit/a79ba565a325d34ae025db6204c171a294b76168))
* **review-audits:** repoint TDD_IMPLEMENTER_MARKER to plugin root, not consumer .claude/ ([#351](https://github.com/rjskene/pipeline/issues/351)) ([aecb809](https://github.com/rjskene/pipeline/commit/aecb809dad9ec666b02484bb9e79fa73f8c2b791))
* **review-logs:** resolve log dir from project root instead of plugin root (same path-math family as [#277](https://github.com/rjskene/pipeline/issues/277)) ([#289](https://github.com/rjskene/pipeline/issues/289)) ([a1d786e](https://github.com/rjskene/pipeline/commit/a1d786e046665d87e03681c9d629e91db7f6c33e))
* **review:** cross-reference [#505](https://github.com/rjskene/pipeline/issues/505) in the [#241](https://github.com/rjskene/pipeline/issues/241) root-cause comment block ([#505](https://github.com/rjskene/pipeline/issues/505)) ([32e447a](https://github.com/rjskene/pipeline/commit/32e447a76751d664dca2d688b9d08681e709b0c4))
* **review:** guard evaluator predicate against gh null PR lookup ([#489](https://github.com/rjskene/pipeline/issues/489)) ([d475265](https://github.com/rjskene/pipeline/commit/d4752654a405e2bfda8f24140d51cd4b45796441))
* **review:** set exec bit on test-rewrite-eval-screenshot-urls.sh for consistency ([a8a8929](https://github.com/rjskene/pipeline/commit/a8a8929dd26dd874b414a92ef4f044635e3adde8))
* **run-queue:** classify_issue uses gh 'linked:&lt;N&gt;' qualifier which returns unrelated PRs, blocking execute dispatch with container-mode rejection ([2ddd2c6](https://github.com/rjskene/pipeline/commit/2ddd2c61f709010809d26490f7aa48c1a0179d25))
* **run-queue:** do not bump BUCKET_ACTIVE on inline dispatch (allow multi-issue slates) ([6a7170b](https://github.com/rjskene/pipeline/commit/6a7170b08e6d787b845d2c8810a668913730d082))
* **run-queue:** gate evaluator_finished_terminal label arm on Evaluation comment ([cd46b13](https://github.com/rjskene/pipeline/commit/cd46b13e13d5b8ff55588251da6b29adaa16af8e))
* **run-queue:** propagate PIPELINE_PROJECT_ROOT to queue-status poll helper ([1ad1dae](https://github.com/rjskene/pipeline/commit/1ad1daed42015f4f53ec0a3fe556755245e3eb66)), closes [#490](https://github.com/rjskene/pipeline/issues/490)
* **run-queue:** runner hangs after evaluator completes without auto-merge (eval verdict Approved + manual-merge flag) ([dc1308e](https://github.com/rjskene/pipeline/commit/dc1308efa0f2e0b615ade6b2f6dc589b1e10bf29))
* **run-queue:** treat evaluator verdict + manual-merge as terminal ([#489](https://github.com/rjskene/pipeline/issues/489)) ([41aecea](https://github.com/rjskene/pipeline/commit/41aecea8874ce67f19c0546493e6f6740d465c82))
* **run-skill:** housekeeping subshells lose PIPELINE_REPO — auto-close-trackers silently no-ops every run ([#290](https://github.com/rjskene/pipeline/issues/290)) ([84b93f7](https://github.com/rjskene/pipeline/commit/84b93f796c4436b0ac00f463cdcb6b637ad34425))
* **run:** fail loud when trackers.json shape is wrong + inline build snippet so EPICS section renders children ([#431](https://github.com/rjskene/pipeline/issues/431)) ([569a249](https://github.com/rjskene/pipeline/commit/569a249ba443913b3c1035b98301c71436378c5f))
* **run:** mandate orchestrator reprint status table into assistant reply ([#424](https://github.com/rjskene/pipeline/issues/424)) ([c23f098](https://github.com/rjskene/pipeline/commit/c23f0986999f3eac17882beee7459b772f039dc4))
* **run:** mandate orchestrator reprint status table into assistant reply ([#424](https://github.com/rjskene/pipeline/issues/424)) ([#426](https://github.com/rjskene/pipeline/issues/426)) ([cc79f61](https://github.com/rjskene/pipeline/commit/cc79f61bc2c9de3768e4aead688ae770d518ebc5))
* **self-audit:** use grep -m1 to avoid SIGPIPE on large transcripts ([#265](https://github.com/rjskene/pipeline/issues/265)) ([#279](https://github.com/rjskene/pipeline/issues/279)) ([e86b1c9](https://github.com/rjskene/pipeline/commit/e86b1c940098f8b38aaf731cbe7b92b126bc0512))
* **settings:** point $schema to schemastore canonical URL ([#142](https://github.com/rjskene/pipeline/issues/142)) ([8c2d72f](https://github.com/rjskene/pipeline/commit/8c2d72fe9a02a0f1d25accfcdfc255025e6c3993))
* **spawn-claude:** accept UPPERCASE PIPELINE_EVAL_CONTAINER_&lt;MODE&gt;_* via shared helper ([#390](https://github.com/rjskene/pipeline/issues/390)) ([5187153](https://github.com/rjskene/pipeline/commit/5187153afaba39cf0e477881176012dd8c0d278f))
* **spawn-claude:** bare-host eval pre-empts container dispatch when --container-mode is missing ([#243](https://github.com/rjskene/pipeline/issues/243)) ([7d0e289](https://github.com/rjskene/pipeline/commit/7d0e289b8f8d01f888b0d0543d89114a98c2c0ad))
* **spawn-claude:** empty-MCP file at /tmp/ collides with container mode — host path unreachable inside container, evaluator exits in &lt;1s ([4137c32](https://github.com/rjskene/pipeline/commit/4137c32ffaf5365dca9d2a51cac620406d448506))
* **spawn-claude:** exit 0 early on inline branch instead of falling through ([01f8424](https://github.com/rjskene/pipeline/commit/01f84246ee882d0a74ad7ff827ed7855cfc3175c))
* **spawn-claude:** namespace slash invocation to /pipeline:${SKILL} (closes [#100](https://github.com/rjskene/pipeline/issues/100)) ([#101](https://github.com/rjskene/pipeline/issues/101)) ([563764d](https://github.com/rjskene/pipeline/commit/563764d825c81428e1ecff8600bec4f776df89e3))
* **spawn-claude:** skip empty-MCP branch under container mode ([#516](https://github.com/rjskene/pipeline/issues/516)) ([ad6c9ce](https://github.com/rjskene/pipeline/commit/ad6c9ce228edd31f135d214361b37547b3415f76))
* **tests:** exclude CHANGELOG.md from removed-file guard (unbreaks release CI) ([#117](https://github.com/rjskene/pipeline/issues/117)) ([a93c9ca](https://github.com/rjskene/pipeline/commit/a93c9ca8be427892ab0dac599855fd6610ff5579))
* **tests:** remove broken test-path-c-args-directive.sh (closes [#88](https://github.com/rjskene/pipeline/issues/88)) ([#105](https://github.com/rjskene/pipeline/issues/105)) ([9827cb1](https://github.com/rjskene/pipeline/commit/9827cb1872914714471673c87295653f18268b1b))
* **tests:** scrub PIPELINE_* from run_helper env to prevent fixture leak ([#425](https://github.com/rjskene/pipeline/issues/425)) ([#433](https://github.com/rjskene/pipeline/issues/433)) ([b3c0b83](https://github.com/rjskene/pipeline/commit/b3c0b83348367c46c768dfdd539a72e2dbe9b6d6))
* **tests:** test-ci-fix-loop.sh flakes in full-suite, passes isolated — likely state leakage ([#369](https://github.com/rjskene/pipeline/issues/369)) ([0223a8e](https://github.com/rjskene/pipeline/commit/0223a8ee1a669b51d42686c63e2272c7792bf0cd))
* **tests:** unbreak release CI on main — exclude CHANGELOG self-reference + drop hard-coded version ([bb4d240](https://github.com/rjskene/pipeline/commit/bb4d2403c86ad97a79024e28fe4a80e94afee7ed))
* use mktemp for audit-superpowers.sh temp files ([96218f7](https://github.com/rjskene/pipeline/commit/96218f74a471643f5a95ae53a1f5c52842454f20))
* use mktemp in evaluate-issue Phase 2b inline audit + revert scope creep ([dfee011](https://github.com/rjskene/pipeline/commit/dfee0113ad88879f04d85678211277163c309ceb))
* **worktree-tools:** accept bare wt-&lt;N&gt; basename in cleanup-worktree.sh discovery ([#365](https://github.com/rjskene/pipeline/issues/365)) ([1be2cd5](https://github.com/rjskene/pipeline/commit/1be2cd5917ed190987cefdaba4cbff0bef88eaae))


### Performance Improvements

* **run:** move status-table render from SKILL.md prose into scripts/render-status-table.sh ([#386](https://github.com/rjskene/pipeline/issues/386)) ([f5f47ff](https://github.com/rjskene/pipeline/commit/f5f47ffa2272e0c2b1428451cc9cefd2f34e7242))
* **run:** quiet git pull + scope merged-PR lookup to active-worktree branches in step 0/1 ([#352](https://github.com/rjskene/pipeline/issues/352)) ([71855e6](https://github.com/rjskene/pipeline/commit/71855e6f2ca5f37e201c1f44a95d5d8fd7b84226))
* **run:** trim SKILL.md by moving examples and analyze-mode spec to references/ ([#376](https://github.com/rjskene/pipeline/issues/376)) ([40767ca](https://github.com/rjskene/pipeline/commit/40767caa9a4f09352a505ff23878a1b75d922d6d))


### Miscellaneous Chores

* cut v0.8.0-rc.2 — mock-web-eval demonstrator wave + dogfood fixes ([#246](https://github.com/rjskene/pipeline/issues/246)) ([8d87332](https://github.com/rjskene/pipeline/commit/8d8733238b16e1a85d7574344e8c57d65f4e1cb1))
* cut v0.8.0-rc.3 — mock-web-eval smoke-test wave + doctor/wiring fixes ([#262](https://github.com/rjskene/pipeline/issues/262)) ([5542995](https://github.com/rjskene/pipeline/commit/5542995eb8784f55251b0fbc013edc25580f43c3))
* cut v0.8.0-rc.5 — bundle five staging PRs ([#279](https://github.com/rjskene/pipeline/issues/279), [#280](https://github.com/rjskene/pipeline/issues/280), [#281](https://github.com/rjskene/pipeline/issues/281), [#282](https://github.com/rjskene/pipeline/issues/282), [#283](https://github.com/rjskene/pipeline/issues/283)) ([a1ebfaa](https://github.com/rjskene/pipeline/commit/a1ebfaaa942bac7420165312981bdaf40969e6a2))
* cut v0.8.0-rc.6 — bundle three staging PRs ([#289](https://github.com/rjskene/pipeline/issues/289), [#290](https://github.com/rjskene/pipeline/issues/290), [#291](https://github.com/rjskene/pipeline/issues/291)) ([21d883d](https://github.com/rjskene/pipeline/commit/21d883d296bfb0a14df60e3d21134f03eb4bd244))
* cut v0.8.1 stable patch — hotfix [#295](https://github.com/rjskene/pipeline/issues/295) enforce-base-branch defense-in-depth ([e2034d9](https://github.com/rjskene/pipeline/commit/e2034d947b122e0796962520eeee12eb018e84e8))
* cut v0.8.2 stable patch — repo-transfer URL retarget ([55c7afe](https://github.com/rjskene/pipeline/commit/55c7afe97a33b4136a965a1788427467bbb434af))
* cut v0.8.3 stable patch — pre-public legacy-identity scrub ([968909e](https://github.com/rjskene/pipeline/commit/968909e114fde5c3d01542c06e98d17f7ee73b87))
* cut v0.9.0-rc.1 ([#332](https://github.com/rjskene/pipeline/issues/332)) ([f28ed9c](https://github.com/rjskene/pipeline/commit/f28ed9c3216bbcb722b3f6663f3c6187aafc7703))
* graduate v0.5.0-rc.1 to v0.5.0 stable ([74248fc](https://github.com/rjskene/pipeline/commit/74248fc96efaa223705e437f6fb55e854573b2d5))
* graduate v0.6.0-rc.1 to v0.6.0 stable ([7c1b220](https://github.com/rjskene/pipeline/commit/7c1b2203b13f26ce046bd0a0ce7456600b968433))
* graduate v0.7.0-rc.1 to v0.7.0 stable ([44a5521](https://github.com/rjskene/pipeline/commit/44a55218abeb7a3c9baa835184d604b52f61e7f6))
* graduate v0.7.1-rc.1 to v0.7.1 stable ([b3547aa](https://github.com/rjskene/pipeline/commit/b3547aa0c8138b1aa7e4cb0b5cf4d341d0bdf0e8))
* graduate v0.7.2-rc.1 to v0.7.2 stable ([9b05199](https://github.com/rjskene/pipeline/commit/9b05199bc7beb928567e3a2c4a3e7876897ca678))
* graduate v0.8.0-rc.6 to v0.8.0 stable ([f669109](https://github.com/rjskene/pipeline/commit/f66910918241ee84f08e4bcf139432b96ff0b784))
* graduate v0.9.0 stable ([#334](https://github.com/rjskene/pipeline/issues/334)) ([a0d2761](https://github.com/rjskene/pipeline/commit/a0d2761c9e018c18f8a4cf475f7dcefae74cfea6))
* release v0.14.0 ([6fd9cd9](https://github.com/rjskene/pipeline/commit/6fd9cd9aecc2710c37a04dafbd99b3829f02f8d2))
* **release:** cut 0.4.0-rc.4 ([56e3c94](https://github.com/rjskene/pipeline/commit/56e3c940987d566f5808e6ca1c346ed36cdc4bda))
* **release:** cut v0.11.0-rc.1 ([#392](https://github.com/rjskene/pipeline/issues/392)) ([3a49266](https://github.com/rjskene/pipeline/commit/3a4926642c53a2312b0378be1617b7da69a40027))
* **release:** cut v0.13.0-rc.1 ([#438](https://github.com/rjskene/pipeline/issues/438)) ([a9e72ea](https://github.com/rjskene/pipeline/commit/a9e72ea63899eadee422113cf0fc9f26ba361898))
* **release:** graduate v0.12.0 stable ([#409](https://github.com/rjskene/pipeline/issues/409)) ([a0c6f39](https://github.com/rjskene/pipeline/commit/a0c6f39921a1c2c91d383e214b840c5bef5e7365))
* **release:** graduate v0.13.0 stable ([#443](https://github.com/rjskene/pipeline/issues/443)) ([efdd001](https://github.com/rjskene/pipeline/commit/efdd001f0b67629d3490605e242a05fd12d64450))
* **release:** graduate v0.14.1-rc.2 to v0.14.1 ([702cb34](https://github.com/rjskene/pipeline/commit/702cb34140f00efd20ceca9aa7e8edc1eff53805))
* **release:** v0.10.0 — graduate rc series to stable ([e93debd](https://github.com/rjskene/pipeline/commit/e93debd34a07c41dd766a71bcaffa9fcf71a6dce))
* **release:** v0.10.0-rc.4 — docs polish + path-A fullsend hardening ([5448a1c](https://github.com/rjskene/pipeline/commit/5448a1c4f55e5651d0b68c132dbbb8c1fe30503b))

## [0.18.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.17.0-rc.1...v0.18.0-rc.1) (2026-05-26)


### Features

* **config:** add PIPELINE_EVAL_ISOLATION + visual-proof vars ([008ee62](https://github.com/rjskene/pipeline/commit/008ee62c37742e2449ca06d9884d39dc79474711))
* **evaluate-issue-pr:** add post-merge screenshot URL rewrite helper ([56eaa66](https://github.com/rjskene/pipeline/commit/56eaa66fc4d4de9a74797c5e0fe2bd5046663b48))
* **evaluator-dispatch:** default browser-eval evaluator to inline Agent dispatch; container path retained behind PIPELINE_EVAL_ISOLATION opt-in ([0c7a27c](https://github.com/rjskene/pipeline/commit/0c7a27c29a95091288d6b80b5a36e60dbddda503))
* **mock-web-eval:** add counter Reset button wired to zero the counter ([62bb856](https://github.com/rjskene/pipeline/commit/62bb856a97cecc5208c910a28f0bd2a0e5315ae7))
* **run-queue:** emit dispatch-inline event with slate-index port broker + migration warning ([36e6799](https://github.com/rjskene/pipeline/commit/36e6799bb9001ca04e02b5a0dd29038df2710461))
* **scripts:** add visual-proof-port-broker.sh ([41da058](https://github.com/rjskene/pipeline/commit/41da058e968b2876e47460492f06416e7b00a8d2))
* **scripts:** add visual-proof-server reaper ([2cd36a2](https://github.com/rjskene/pipeline/commit/2cd36a22d91fe7f539aa008bab6b3074f8888291))
* **spawn-claude:** isolation-gated inline browser-eval dispatch + Playwright-MCP probe ([0a3d71d](https://github.com/rjskene/pipeline/commit/0a3d71d388372dcb4f4fbe03f5ebbbd293bd7617))


### Bug Fixes

* **derive-pr-title:** non-canonical conventional-commit types double-prefix to chore(general): instead of normalizing the type and preserving the scope ([c2cdcd7](https://github.com/rjskene/pipeline/commit/c2cdcd7da4ba8a61c41bedd46972e2bd9d670f4d))
* **derive-pr-title:** normalize non-canonical conventional-commit types ([#507](https://github.com/rjskene/pipeline/issues/507)) ([f2288ff](https://github.com/rjskene/pipeline/commit/f2288ff058751c78ac9143f5570249439dfeed78))
* **evaluate-issue-pr:** autonomous greenlight auto-merge collapses Option A screenshot review window — eval-comment URLs 404 before any human sees them ([c36c381](https://github.com/rjskene/pipeline/commit/c36c381b44eae720eafa11e317458eabe3424797))
* **evaluate-issue-pr:** rewrite screenshot URLs to merge-SHA post auto-merge ([45ff742](https://github.com/rjskene/pipeline/commit/45ff742eed7fc470e6641636df8530f24e8e213d))
* **mock-web-eval:** regression of [#241](https://github.com/rjskene/pipeline/issues/241) — /pipeline:* slash commands again not discoverable inside container ([fd30837](https://github.com/rjskene/pipeline/commit/fd30837f6b39b9e74fe812c40b1709c90540817f))
* **mock-web-eval:** restore /pipeline:* discoverability inside container ([#505](https://github.com/rjskene/pipeline/issues/505)) ([ed7e6d3](https://github.com/rjskene/pipeline/commit/ed7e6d3927a1ac7646b5e965199e88ce5b8d2544))
* **review:** cross-reference [#505](https://github.com/rjskene/pipeline/issues/505) in the [#241](https://github.com/rjskene/pipeline/issues/241) root-cause comment block ([#505](https://github.com/rjskene/pipeline/issues/505)) ([32e447a](https://github.com/rjskene/pipeline/commit/32e447a76751d664dca2d688b9d08681e709b0c4))
* **review:** set exec bit on test-rewrite-eval-screenshot-urls.sh for consistency ([a8a8929](https://github.com/rjskene/pipeline/commit/a8a8929dd26dd874b414a92ef4f044635e3adde8))
* **run-queue:** classify_issue uses gh 'linked:&lt;N&gt;' qualifier which returns unrelated PRs, blocking execute dispatch with container-mode rejection ([2ddd2c6](https://github.com/rjskene/pipeline/commit/2ddd2c61f709010809d26490f7aa48c1a0179d25))
* **run-queue:** do not bump BUCKET_ACTIVE on inline dispatch (allow multi-issue slates) ([6a7170b](https://github.com/rjskene/pipeline/commit/6a7170b08e6d787b845d2c8810a668913730d082))
* **spawn-claude:** empty-MCP file at /tmp/ collides with container mode — host path unreachable inside container, evaluator exits in &lt;1s ([4137c32](https://github.com/rjskene/pipeline/commit/4137c32ffaf5365dca9d2a51cac620406d448506))
* **spawn-claude:** exit 0 early on inline branch instead of falling through ([01f8424](https://github.com/rjskene/pipeline/commit/01f84246ee882d0a74ad7ff827ed7855cfc3175c))
* **spawn-claude:** skip empty-MCP branch under container mode ([#516](https://github.com/rjskene/pipeline/issues/516)) ([ad6c9ce](https://github.com/rjskene/pipeline/commit/ad6c9ce228edd31f135d214361b37547b3415f76))

## [0.17.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.16.0-rc.1...v0.17.0-rc.1) (2026-05-25)


### Features

* **evaluate-issue-pr:** auto-apply manual-merge label on block-* skip ([#489](https://github.com/rjskene/pipeline/issues/489)) ([6116835](https://github.com/rjskene/pipeline/commit/6116835bbc494aa92efc68e0e2a3b3d29cbb6f0c))
* **parse-tracker-children:** add --fallback-mentions scan mode ([4280c83](https://github.com/rjskene/pipeline/commit/4280c8388c68311dd28f2706be3e3ed28adf3534))
* **run-queue:** add evaluator_finished_terminal predicate ([#489](https://github.com/rjskene/pipeline/issues/489)) ([486fe75](https://github.com/rjskene/pipeline/commit/486fe75fc91cb1787d33ede2209b7d3eabb7f8a8))


### Bug Fixes

* **auto-close-trackers:** fall back to body #NNN scan when ## Rollout sequence missing ([4aa28d9](https://github.com/rjskene/pipeline/commit/4aa28d9b28c2660fffb3a72793501220a6db7242))
* **auto-close-trackers:** trackers without '## Rollout sequence' checklist skipped even when all children closed ([a338f7f](https://github.com/rjskene/pipeline/commit/a338f7fb1acd9d524018a0c0f1f0e0fe391eb865))
* **queue-status:** recurring 'could not locate consumer repo' error during queue poll ([3ce8d8d](https://github.com/rjskene/pipeline/commit/3ce8d8db76198644b6ebc0f9c9790549088ed8ff))
* **review:** guard evaluator predicate against gh null PR lookup ([#489](https://github.com/rjskene/pipeline/issues/489)) ([d475265](https://github.com/rjskene/pipeline/commit/d4752654a405e2bfda8f24140d51cd4b45796441))
* **run-queue:** gate evaluator_finished_terminal label arm on Evaluation comment ([cd46b13](https://github.com/rjskene/pipeline/commit/cd46b13e13d5b8ff55588251da6b29adaa16af8e))
* **run-queue:** propagate PIPELINE_PROJECT_ROOT to queue-status poll helper ([1ad1dae](https://github.com/rjskene/pipeline/commit/1ad1daed42015f4f53ec0a3fe556755245e3eb66)), closes [#490](https://github.com/rjskene/pipeline/issues/490)
* **run-queue:** runner hangs after evaluator completes without auto-merge (eval verdict Approved + manual-merge flag) ([dc1308e](https://github.com/rjskene/pipeline/commit/dc1308efa0f2e0b615ade6b2f6dc589b1e10bf29))
* **run-queue:** treat evaluator verdict + manual-merge as terminal ([#489](https://github.com/rjskene/pipeline/issues/489)) ([41aecea](https://github.com/rjskene/pipeline/commit/41aecea8874ce67f19c0546493e6f6740d465c82))

## [0.16.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.15.0-rc.1...v0.16.0-rc.1) (2026-05-25)


### Features

* **release:** switch to merge commits to preserve per-PR CHANGELOG entries ([3ccf15c](https://github.com/rjskene/pipeline/commit/3ccf15c1c7884869e05e09bfc44a823576326c1d))

## [0.15.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.14.2...v0.15.0-rc.1) (2026-05-25)


### release

* v0.15.0-rc.1 (staging → main) ([#485](https://github.com/rjskene/pipeline/issues/485)) ([dbfc127](https://github.com/rjskene/pipeline/commit/dbfc127f400439d98afa87c10892735afe951ae4))

## [0.14.2](https://github.com/rjskene/pipeline/compare/v0.14.2-rc.1...v0.14.2) (2026-05-24)


### release

* v0.14.2 (staging → main) ([#479](https://github.com/rjskene/pipeline/issues/479)) ([48999e1](https://github.com/rjskene/pipeline/commit/48999e11fea6c7c3daa475cdba6d943f34697107))

## [0.14.2-rc.1](https://github.com/rjskene/pipeline/compare/v0.14.1...v0.14.2-rc.1) (2026-05-24)


### release

* v0.14.2-rc.1 (staging → main) ([#477](https://github.com/rjskene/pipeline/issues/477)) ([727b9be](https://github.com/rjskene/pipeline/commit/727b9bec46ac2f99dae1abdad5f87bf45bad461c))

## [0.14.1](https://github.com/rjskene/pipeline/compare/v0.14.1-rc.2...v0.14.1) (2026-05-24)


### Miscellaneous Chores

* **release:** graduate v0.14.1-rc.2 to v0.14.1 ([702cb34](https://github.com/rjskene/pipeline/commit/702cb34140f00efd20ceca9aa7e8edc1eff53805))

## [0.14.1-rc.2](https://github.com/rjskene/pipeline/compare/v0.14.1-rc.1...v0.14.1-rc.2) (2026-05-24)


### release

* v0.14.1-rc.2 (staging → main) ([#470](https://github.com/rjskene/pipeline/issues/470)) ([6b2a6c8](https://github.com/rjskene/pipeline/commit/6b2a6c89705d93386e52cfdd06fed53db42322f5))

## [0.14.1-rc.1](https://github.com/rjskene/pipeline/compare/v0.14.0...v0.14.1-rc.1) (2026-05-24)


### release

* v0.14.1-rc.1 (staging → main) ([#466](https://github.com/rjskene/pipeline/issues/466)) ([d9a956a](https://github.com/rjskene/pipeline/commit/d9a956aeb168f27a355456f7c18eb353b0828ddc))

## [0.14.0](https://github.com/rjskene/pipeline/compare/v0.14.0-rc.2...v0.14.0) (2026-05-24)


### Miscellaneous Chores

* release v0.14.0 ([6fd9cd9](https://github.com/rjskene/pipeline/commit/6fd9cd9aecc2710c37a04dafbd99b3829f02f8d2))

## [0.14.0-rc.2](https://github.com/rjskene/pipeline/compare/v0.14.0-rc.1...v0.14.0-rc.2) (2026-05-23)


### release

* v0.14.0-rc.2 (staging → main) ([#452](https://github.com/rjskene/pipeline/issues/452)) ([ea30748](https://github.com/rjskene/pipeline/commit/ea30748df5643b4c805d9618d24a84ff98c7a5a3))

## [0.14.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.13.0...v0.14.0-rc.1) (2026-05-23)


### release

* v0.14.0-rc.1 (staging → main) ([#448](https://github.com/rjskene/pipeline/issues/448)) ([e572c62](https://github.com/rjskene/pipeline/commit/e572c62d971b365ddd2efff9ca4e8e383079dc27))

## [0.13.0](https://github.com/rjskene/pipeline/compare/v0.13.0-rc.1...v0.13.0) (2026-05-23)


### Miscellaneous Chores

* **release:** graduate v0.13.0 stable ([#443](https://github.com/rjskene/pipeline/issues/443)) ([efdd001](https://github.com/rjskene/pipeline/commit/efdd001f0b67629d3490605e242a05fd12d64450))

## [0.13.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.12.1-rc.1...v0.13.0-rc.1) (2026-05-23)


### Miscellaneous Chores

* **release:** cut v0.13.0-rc.1 ([#438](https://github.com/rjskene/pipeline/issues/438)) ([a9e72ea](https://github.com/rjskene/pipeline/commit/a9e72ea63899eadee422113cf0fc9f26ba361898))

## [0.12.1-rc.1](https://github.com/rjskene/pipeline/compare/v0.12.0...v0.12.1-rc.1) (2026-05-22)


### Bug Fixes

* **run:** mandate orchestrator reprint status table into assistant reply ([#424](https://github.com/rjskene/pipeline/issues/424)) ([#426](https://github.com/rjskene/pipeline/issues/426)) ([cc79f61](https://github.com/rjskene/pipeline/commit/cc79f61bc2c9de3768e4aead688ae770d518ebc5))

## [0.12.0](https://github.com/rjskene/pipeline/compare/v0.12.0-rc.1...v0.12.0) (2026-05-22)


### Miscellaneous Chores

* **release:** graduate v0.12.0 stable ([#409](https://github.com/rjskene/pipeline/issues/409)) ([a0c6f39](https://github.com/rjskene/pipeline/commit/a0c6f39921a1c2c91d383e214b840c5bef5e7365))

## [0.12.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.11.0-rc.1...v0.12.0-rc.1) (2026-05-22)


### Features

* **docs:** system foundation — docs/process-maps.md (new) + classify-issue SKILL (PATH owner) ([#401](https://github.com/rjskene/pipeline/issues/401)) ([e7376c3](https://github.com/rjskene/pipeline/commit/e7376c3c1a1460243461145223ae3ccd0932e975))

## [0.11.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.10.0...v0.11.0-rc.1) (2026-05-22)


### Miscellaneous Chores

* **release:** cut v0.11.0-rc.1 ([#392](https://github.com/rjskene/pipeline/issues/392)) ([3a49266](https://github.com/rjskene/pipeline/commit/3a4926642c53a2312b0378be1617b7da69a40027))

## [0.10.0](https://github.com/rjskene/pipeline/compare/v0.10.0-rc.4...v0.10.0) (2026-05-21)


### Miscellaneous Chores

* **release:** v0.10.0 — graduate rc series to stable ([#380](https://github.com/rjskene/pipeline/issues/380)) ([e93debd](https://github.com/rjskene/pipeline/commit/e93debd34a07c41dd766a71bcaffa9fcf71a6dce))

## [0.10.0-rc.4](https://github.com/rjskene/pipeline/compare/v0.10.0-rc.3...v0.10.0-rc.4) (2026-05-21)


### Miscellaneous Chores

* **release:** v0.10.0-rc.4 — docs polish + path-A fullsend hardening ([#378](https://github.com/rjskene/pipeline/issues/378)) ([5448a1c](https://github.com/rjskene/pipeline/commit/5448a1c4f55e5651d0b68c132dbbb8c1fe30503b))

## [0.10.0-rc.3](https://github.com/rjskene/pipeline/compare/v0.10.0-rc.2...v0.10.0-rc.3) (2026-05-21)


### release

* v0.10.0-rc.3 ([#372](https://github.com/rjskene/pipeline/issues/372)) ([6c37159](https://github.com/rjskene/pipeline/commit/6c3715916c5897d4c632dcd0f473331955d0e176))

## [0.10.0-rc.2](https://github.com/rjskene/pipeline/compare/v0.10.0-rc.1...v0.10.0-rc.2) (2026-05-21)


### release

* v0.10.0-rc.2 ([#366](https://github.com/rjskene/pipeline/issues/366)) ([724254a](https://github.com/rjskene/pipeline/commit/724254a81d0629636f92b5381a508b3b8d298c82))

## [0.10.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.9.0...v0.10.0-rc.1) (2026-05-20)


### release

* v0.10.0-rc.1 ([#348](https://github.com/rjskene/pipeline/issues/348)) ([f3b12d4](https://github.com/rjskene/pipeline/commit/f3b12d431da7434dfa5031b55063ce479e2a29c7))

## [0.9.0](https://github.com/rjskene/pipeline/compare/v0.9.0-rc.1...v0.9.0) (2026-05-20)


### Miscellaneous Chores

* graduate v0.9.0 stable ([#334](https://github.com/rjskene/pipeline/issues/334)) ([a0d2761](https://github.com/rjskene/pipeline/commit/a0d2761c9e018c18f8a4cf475f7dcefae74cfea6))

## [0.9.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.8.3...v0.9.0-rc.1) (2026-05-20)


### Miscellaneous Chores

* cut v0.9.0-rc.1 ([#332](https://github.com/rjskene/pipeline/issues/332)) ([f28ed9c](https://github.com/rjskene/pipeline/commit/f28ed9c3216bbcb722b3f6663f3c6187aafc7703))

## [0.8.3](https://github.com/rjskene/pipeline/compare/v0.8.2...v0.8.3) (2026-05-19)


### Miscellaneous Chores

* cut v0.8.3 stable patch — pre-public legacy-identity scrub ([#307](https://github.com/rjskene/pipeline/issues/307)) ([968909e](https://github.com/rjskene/pipeline/commit/968909e114fde5c3d01542c06e98d17f7ee73b87))

## [0.8.2](https://github.com/rjskene/pipeline/compare/v0.8.1...v0.8.2) (2026-05-19)


### Miscellaneous Chores

* cut v0.8.2 stable patch — repo-transfer URL retarget ([#304](https://github.com/rjskene/pipeline/issues/304)) ([55c7afe](https://github.com/rjskene/pipeline/commit/55c7afe97a33b4136a965a1788427467bbb434af))

## [0.8.1](https://github.com/rjskene/pipeline/compare/v0.8.0...v0.8.1) (2026-05-18)


### Miscellaneous Chores

* cut v0.8.1 stable patch — hotfix [#295](https://github.com/rjskene/pipeline/issues/295) enforce-base-branch defense-in-depth ([#301](https://github.com/rjskene/pipeline/issues/301)) ([e2034d9](https://github.com/rjskene/pipeline/commit/e2034d947b122e0796962520eeee12eb018e84e8))

## [0.8.0](https://github.com/rjskene/pipeline/compare/v0.8.0-rc.6...v0.8.0) (2026-05-18)


### Miscellaneous Chores

* graduate v0.8.0-rc.6 to v0.8.0 stable ([#298](https://github.com/rjskene/pipeline/issues/298)) ([f669109](https://github.com/rjskene/pipeline/commit/f66910918241ee84f08e4bcf139432b96ff0b784))

## [0.8.0-rc.6](https://github.com/rjskene/pipeline/compare/v0.8.0-rc.5...v0.8.0-rc.6) (2026-05-18)


### Miscellaneous Chores

* cut v0.8.0-rc.6 — bundle three staging PRs ([#296](https://github.com/rjskene/pipeline/issues/296)) ([21d883d](https://github.com/rjskene/pipeline/commit/21d883d296bfb0a14df60e3d21134f03eb4bd244))

## [0.8.0-rc.5](https://github.com/rjskene/pipeline/compare/v0.8.0-rc.4...v0.8.0-rc.5) (2026-05-18)


### Miscellaneous Chores

* cut v0.8.0-rc.5 — bundle five staging PRs ([#284](https://github.com/rjskene/pipeline/issues/284)) ([a1ebfaa](https://github.com/rjskene/pipeline/commit/a1ebfaaa942bac7420165312981bdaf40969e6a2))

## [0.8.0-rc.4](https://github.com/rjskene/pipeline/compare/v0.8.0-rc.3...v0.8.0-rc.4) (2026-05-18)


### release

* cut v0.8.0-rc.4 from staging ([#275](https://github.com/rjskene/pipeline/issues/275)) ([b71d590](https://github.com/rjskene/pipeline/commit/b71d590d2e2f6802c98eb622c8e0b9f3f1dd72eb))

## [0.8.0-rc.3](https://github.com/rjskene/pipeline/compare/v0.8.0-rc.2...v0.8.0-rc.3) (2026-05-18)


### Miscellaneous Chores

* cut v0.8.0-rc.3 — mock-web-eval smoke-test wave + doctor/wiring fixes ([#262](https://github.com/rjskene/pipeline/issues/262)) ([5542995](https://github.com/rjskene/pipeline/commit/5542995eb8784f55251b0fbc013edc25580f43c3))

## [0.8.0-rc.2](https://github.com/rjskene/pipeline/compare/v0.8.0-rc.1...v0.8.0-rc.2) (2026-05-18)


### Miscellaneous Chores

* cut v0.8.0-rc.2 — mock-web-eval demonstrator wave + dogfood fixes ([#246](https://github.com/rjskene/pipeline/issues/246)) ([8d87332](https://github.com/rjskene/pipeline/commit/8d8733238b16e1a85d7574344e8c57d65f4e1cb1))

## [0.8.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.7.2...v0.8.0-rc.1) (2026-05-17)


### release

* cut v0.8.0-rc.1 (dev channel) ([#228](https://github.com/rjskene/pipeline/issues/228)) ([4e2ef6f](https://github.com/rjskene/pipeline/commit/4e2ef6f79fd359e27f9dd02a5edb21be74f01c7f))

## [0.7.2](https://github.com/rjskene/pipeline/compare/v0.7.2-rc.1...v0.7.2) (2026-05-17)


### release

* cut v0.7.2 (stable graduation from rc.1) ([#209](https://github.com/rjskene/pipeline/issues/209)) ([0983504](https://github.com/rjskene/pipeline/commit/098350473b7dc013f32b09deb35d0650164bde7e))

## [0.7.2-rc.1](https://github.com/rjskene/pipeline/compare/v0.7.1...v0.7.2-rc.1) (2026-05-17)


### release

* cut v0.7.2-rc.1 (back-sync regression fix) ([#207](https://github.com/rjskene/pipeline/issues/207)) ([df3246e](https://github.com/rjskene/pipeline/commit/df3246ed6ba44437d0c2b3ccd849c729eea0f4de))

## [0.7.1](https://github.com/rjskene/pipeline/compare/v0.7.0...v0.7.1) (2026-05-17)


### release

* cut v0.7.1 (stable graduation from rc.1) ([#203](https://github.com/rjskene/pipeline/issues/203)) ([b961968](https://github.com/rjskene/pipeline/commit/b961968c3b9e7d22e090911dfffd7e5f0b6cfe2b))
* cut v0.7.1-rc.1 (back-sync workflow fix) ([#201](https://github.com/rjskene/pipeline/issues/201)) ([a3dd742](https://github.com/rjskene/pipeline/commit/a3dd7427035031c90aa61ba5eef3fd7fb18efbbd))

## [0.7.0](https://github.com/rjskene/pipeline/compare/v0.7.0-rc.1...v0.7.0) (2026-05-16)


### release

* cut v0.7.0 (stable graduation from rc.1) ([#197](https://github.com/rjskene/pipeline/issues/197)) ([0430feb](https://github.com/rjskene/pipeline/commit/0430febdb899362321df8da0856e700ff649d90d))

## [0.7.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.6.0...v0.7.0-rc.1) (2026-05-16)


### release

* cut v0.7.0-rc.1 ([#195](https://github.com/rjskene/pipeline/issues/195)) ([0fad7c4](https://github.com/rjskene/pipeline/commit/0fad7c41bdbd06c6a5dc7d2f0126b6fca3c8eee3))

## [0.6.0](https://github.com/rjskene/pipeline/compare/v0.6.0-rc.1...v0.6.0) (2026-05-16)


### release

* cut v0.6.0 (stable graduation from rc.1) ([#191](https://github.com/rjskene/pipeline/issues/191)) ([ffba3dd](https://github.com/rjskene/pipeline/commit/ffba3ddea9514734314bf0fd47a643cca9eefb3b))

## [0.6.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.5.0...v0.6.0-rc.1) (2026-05-16)


### release

* cut v0.6.0-rc.1 (consumer_drift drift report for [#187](https://github.com/rjskene/pipeline/issues/187)) ([#189](https://github.com/rjskene/pipeline/issues/189)) ([fc8ac85](https://github.com/rjskene/pipeline/commit/fc8ac854a06655dcf9d69bd5e63ce604f873a22d))

## [0.5.0](https://github.com/rjskene/pipeline/compare/v0.5.0-rc.1...v0.5.0) (2026-05-16)


### release

* cut v0.5.0 (stable graduation from rc.1) ([#185](https://github.com/rjskene/pipeline/issues/185)) ([5500533](https://github.com/rjskene/pipeline/commit/5500533e506c9fc1471fad0b385ebc4727c225eb))

## [0.5.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.4.0...v0.5.0-rc.1) (2026-05-16)


### release

* cut v0.5.0-rc.1 (consumer-install hardening tracker [#178](https://github.com/rjskene/pipeline/issues/178)) ([#183](https://github.com/rjskene/pipeline/issues/183)) ([a30f0e8](https://github.com/rjskene/pipeline/commit/a30f0e83e6598e2966f5721ec5d1671604153bad))

## [0.4.0](https://github.com/rjskene/pipeline/compare/v0.4.0-rc.4...v0.4.0) (2026-05-15)


### release

* cut v0.4.0 (stable graduation) ([f4db262](https://github.com/rjskene/pipeline/commit/f4db26201d9c1800df99307ed01e55f7b9bd0d37))

## [0.4.0-rc.4](https://github.com/rjskene/pipeline/compare/v0.4.0-rc.3...v0.4.0-rc.4) (2026-05-15)


### Miscellaneous Chores

* **release:** cut 0.4.0-rc.4 ([56e3c94](https://github.com/rjskene/pipeline/commit/56e3c940987d566f5808e6ca1c346ed36cdc4bda))

## [0.4.0-rc.3](https://github.com/rjskene/pipeline/compare/v0.4.0-rc.2...v0.4.0-rc.3) (2026-05-15)


### release

* cut v0.4.0-rc.3 (dev channel) ([#162](https://github.com/rjskene/pipeline/issues/162)) ([80b64c6](https://github.com/rjskene/pipeline/commit/80b64c6ab3d8b1f04621d958ecf9fe9a04ac3db9))

## [0.4.0-rc.2](https://github.com/rjskene/pipeline/compare/v0.4.0-rc.1...v0.4.0-rc.2) (2026-05-15)


### release

* cut v0.4.0-rc.2 (dev channel) ([#153](https://github.com/rjskene/pipeline/issues/153)) ([bbb1dc2](https://github.com/rjskene/pipeline/commit/bbb1dc2b08fdbf4e037477998197e3bc71d12d94))

## [0.4.0-rc.1](https://github.com/rjskene/pipeline/compare/v0.3.1...v0.4.0-rc.1) (2026-05-15)


### release

* cut v0.4.0-rc.1 (dev channel) ([#130](https://github.com/rjskene/pipeline/issues/130)) ([b0cef7c](https://github.com/rjskene/pipeline/commit/b0cef7c10d9b7c3c93a009240c98952b526aaa06))

## [0.3.1](https://github.com/rjskene/pipeline/compare/v0.3.0...v0.3.1) (2026-05-14)


### Bug Fixes

* **tests:** exclude CHANGELOG.md from removed-file guard (unbreaks release CI) ([#117](https://github.com/rjskene/pipeline/issues/117)) ([a93c9ca](https://github.com/rjskene/pipeline/commit/a93c9ca8be427892ab0dac599855fd6610ff5579))

## [0.3.0](https://github.com/rjskene/pipeline/compare/v0.2.0...v0.3.0) (2026-05-14)


### Features

* **execute-issue-plan:** detect CI-blocking markers in PR titles and commit subjects ([#109](https://github.com/rjskene/pipeline/issues/109)) ([b0c5176](https://github.com/rjskene/pipeline/commit/b0c5176d17be384243a9996d94f653871d9ed3dd))
* **execute-issue-pr:** CI-fix loop — re-dispatch executor on CI failure with bounded retry budget ([#113](https://github.com/rjskene/pipeline/issues/113)) ([2eb1cf9](https://github.com/rjskene/pipeline/commit/2eb1cf90bb74b932c11b7599a638f78820283bfb)), closes [#52](https://github.com/rjskene/pipeline/issues/52)
* **pipeline:** orchestrator awareness of release-please PRs (autorelease: pending) ([#112](https://github.com/rjskene/pipeline/issues/112)) ([03de881](https://github.com/rjskene/pipeline/commit/03de881664856d1db8fbb7fa56b6bd9c7418866b)), closes [#51](https://github.com/rjskene/pipeline/issues/51)
* **pipeline:** Stop-hook enforces CI-wait on PR eval ([#114](https://github.com/rjskene/pipeline/issues/114)) ([5bd9cca](https://github.com/rjskene/pipeline/commit/5bd9ccac7e9e7171bfd19406357335c6ca1489b6))
* **plugin:** register slash commands via plugin auto-discovery (drop .template suffix) ([#94](https://github.com/rjskene/pipeline/issues/94)) ([e2e074b](https://github.com/rjskene/pipeline/commit/e2e074ba2338382da3012b68b058af7a178b6272))
* **release:** install release-please workflow + config (closes [#104](https://github.com/rjskene/pipeline/issues/104)) ([#106](https://github.com/rjskene/pipeline/issues/106)) ([1f5201b](https://github.com/rjskene/pipeline/commit/1f5201b92c309aa28324b4b6ab8290680638b17e))


### Bug Fixes

* **plugin:** drop hard superpowers dependency from plugin.json (closes [#102](https://github.com/rjskene/pipeline/issues/102)) ([#103](https://github.com/rjskene/pipeline/issues/103)) ([e15ca5b](https://github.com/rjskene/pipeline/commit/e15ca5b44e7a715e1b78949e38b7a918d2bb2734))
* **spawn-claude:** namespace slash invocation to /pipeline:${SKILL} (closes [#100](https://github.com/rjskene/pipeline/issues/100)) ([#101](https://github.com/rjskene/pipeline/issues/101)) ([563764d](https://github.com/rjskene/pipeline/commit/563764d825c81428e1ecff8600bec4f776df89e3))
* **tests:** remove broken test-path-c-args-directive.sh (closes [#88](https://github.com/rjskene/pipeline/issues/88)) ([#105](https://github.com/rjskene/pipeline/issues/105)) ([9827cb1](https://github.com/rjskene/pipeline/commit/9827cb1872914714471673c87295653f18268b1b))
