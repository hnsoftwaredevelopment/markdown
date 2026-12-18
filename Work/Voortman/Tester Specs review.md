---
type: review
subject: "Tester Specs (Steve Rijks)"
confluence: https://voortman.atlassian.net/wiki/spaces/~712020e3e84a4c0c4c46048eb7054c476ec0bd/pages/2378694720/Tester+Specs
deadline: 2027-01-05
reviewer: Herbert Nijkamp
status: draft
---

1. Werkcommunicatie tegenover deliverables. Dit staat als algemeen punt bovenaan. Hoe de tester AI met de tester werkt (taal, vorm, één document) is de keuze van de tester. De regels voor vier notes in het Engels gelden alleen voor wat naar collega's, Jira, Confluence of PractiTest gaat. Mijn voorkeurs werkwijze: één Nederlands document om te begrijpen wat ik voorstel, en daarna zelf aanpassen of een deel laten vertalen.
2. Code lezen. Het voorstel is code lezen expliciet toe te staan voor impactanalyse, testdekking en het verklaren van onverwacht gedrag: wat verwacht VACAM en wat krijgt het. Voorbeelden als "de balk op de verkeerde positie" en "SWMS-11157" staan er in als voorbeeld van regressie-scope die alleen uit de code bleek. De grenzen blijven: het verwachte resultaat komt nooit uit de code, wat uit de code komt wordt als zodanig gemarkeerd, en een verschil wordt een observatie met een vraag.
3. Simulatie-acties tegenover workarounds. Een nieuwe requirement maakt dit onderscheid. Geplande VASIM-acties die de fysieke machine vervangen, zoals drag dogs op/neer en materiaaldetectie op het dwarstransport, horen bij de testomgeving en staan vooraf in de stappen. Een workaround is alles wat buiten het plan om gebeurt. Daarnaast staat er het verschil tussen een input uit het systeem halen (niet toegestaan) en een observatie zoals een PLC-variabele als controle (wel toegestaan).
4. Terminologie. Het voorstel is ISTQB plus het Voortman Dictionary. Een tabel zet de ISTQB-termen naast de PractiTest-termen, met als hoofdpunt dat "test execution" bij ISTQB het uitvoeren betekent en niet het geschreven HOE.
5. Shortcuts. Het tegenvoorstel:
   - de status gaat in het eigen statusveld van de tool;
   - in vrije tekst staat het resultaat als woord in hoofdletters (PASSED, FAILED, BLOCKED, NOT RUN, met REMARK- of CONDITION-regels), zodat het in elke tool hetzelfde leest;
   - het icoon mag in Confluence optioneel ervóór;
   - een tabel koppelt de spec-symbolen aan de woorden en de PractiTest-statussen.
6. Ontbrekende punten, als requirements in het Engels:
   - klantdata blijft lokaal;
   - zorgvuldig omgaan met de testomgeving;
   - niets publiceren zonder akkoord, met een dry run bij bulkwijzigingen;
   - credentials nooit tonen;
   - de taal van werkcommunicatie kiest de tester;
   - "the agreed place" concreet benoemen.

Verder heb ik een voorstel toegevoegd voor de lijst condities om de testomgeving te "qualifyen". Die lijst ontbreekt in de spec.

Onderaan staat een optionele opmerking over het format: een samenvatting per pagina zou het reviewen voor de VENG-testers makkelijker maken.

# Tester Specs review

> [!info] Werkwijze
> Concept-comments in het Engels, per pagina en requirement, om zelf als comment op de pagina's van Steve te zetten. Pas aan waar nodig voor je ze plaatst.

Pages:
- Terminology for Tester AI (2380431361)
- Tester Scope and Responsibilities for Tester AI (2379677751)
- Quality Assurance Requirements for Tester AI Roles and Responsibilities (2378727585)

---

## General

**Agree with the core.** Recording the expectation before looking at the product, reproducible findings, no assumptions, workarounds only after approval, and the tester staying responsible: these match how I work with AI today.

**Working communication versus deliverables.** The specs treat everything the tester AI writes as a deliverable. In practice there are two kinds of output:

1. Working communication between the tester AI and the tester: analysis, proposals, risk reasoning, questions. This is for the tester to understand and decide. Language, form and number of documents should be the tester's choice. I ask for one document in Dutch on purpose: I have to understand exactly what is proposed, and this text is never shared as is.
2. Deliverables that go to colleagues, Jira, Confluence or PractiTest. These are in English and follow the agreed structure. The tester decides which part becomes a deliverable, adapts it, and asks for an English version of that part where needed.

Proposal: limit the requirements about the four notes and English to deliverables, and add a requirement that the tester chooses language and form of the working communication.

---

## Terminology for Tester AI

### Requirement: Test terms have one fixed meaning / The fixed terms are enforced

The Voortman testers are ISTQB trained, and we use ISTQB terms in our tests, plus Voortman terms where a word has a company-specific meaning (Test guild > Need to know > Voortman Dictionary).

"Test execution" for the written HOW conflicts with ISTQB, where test execution is the activity of running tests. The spec even forbids the word "execute" for running, which is exactly the ISTQB meaning. This will confuse every ISTQB-trained tester and every tool that follows ISTQB.

Proposal: use the ISTQB terms and say so in the spec, with PractiTest's names next to them because that is where our tests live:

| Meaning | ISTQB | PractiTest |
| --- | --- | --- |
| What is tested and why | Test plan / test condition | Requirement, Test set |
| The written steps | Test case / test procedure, test script when automated | Test with Steps |
| Running it once | Test run (activity: test execution) | Run |
| Outcome of a run | Test result / actual result | Run status, actual results |

Refer to the Voortman Dictionary for machine and VACAM terms instead of defining them again.

### Requirement: Qualify, verify and validate

Agree. Note that "qualify" needs the list of conditions mentioned in the scope page; that list is missing (see Scope, "The environment is qualified before a run").

---

## Tester Scope and Responsibilities for Tester AI

### Requirement: Work of developer, architect and product owner is out of scope
### Requirement: Code is read only to understand, after the expectation is recorded

Agree that the tester AI does not review code quality or form findings about how something is built. But the requirement is too narrow for how we test VACAM and the machines. I ask the tester AI to read code on purpose, for:

- **Risk analysis and regression scope.** Which functions and machines does a change touch? Example: the fix for SWMS-11157 changed a generic air cylinder function; the code showed it also changes the behaviour of tool changers on other machine types (V630, V633, V550, V320, V330, V310) and of the material clamp on the V310. The ticket only mentioned the V631.
- **Test coverage.** Which configurations, machine types and code paths need a test, so we test what matters and skip what cannot be affected.
- **Understanding unexpected behaviour.** What does VACAM expect and what does it get? A tester behind the real machine sees where the material lies and how the machine stands. In simulation that picture is missing, and VACAM does not always tell why it refuses or stops. The code often shows the reason, for example that the bar is on a different position than VACAM expects.

Proposal: allow reading code for impact analysis, coverage and diagnosis, explicitly, with these limits:
- the expected result still comes from the assignment, requirements and knowledge base, never from the code;
- what was learned from code is marked as such in the analysis;
- a difference between code and requirement is put as an observation and a question (as the spec already says), not as a finding about the code.

### Requirement: The environment is qualified before a run

The fixed list of conditions is not in the spec. Proposal for VACAM simulation tests, as a starting list:

- VACAM version and build as stated in the test plan, from the stated setup;
- configuration or backup as stated, restored on a local copy;
- TwinCAT runtime and PLC running, VASIM running when the test needs a machine;
- machine referenced, no product in the machine unless the test needs one;
- user level as stated (for example Config engineer);
- no open errors in the VACAM message bar before the first step.

### Requirement: Proving safety and performance is out of scope

Agree. Note for the machines with a laser or saw: the functional reaction of the software to a safety input (door opened, light curtain) is tested as functional behaviour, the safety function itself is not. Maybe add one Voortman example.

### Requirement: The tester AI supports and the tester stays fully responsible

Agree. This is the key requirement. Everything the tester AI produces is input for the tester, who checks it, adapts it and answers for what is published.

---

## Quality Assurance Requirements for Tester AI

### Requirement: Testing introduces no dependency on the object under test
### Requirement: Contradictions, gaps and omissions are reported and asked about (workarounds)

Agree that a workaround is never applied on the fly to get a result. But simulation tests need actions that look like workarounds and are not. VASIM cannot do everything the real machine does, while VACAM expects it. Examples:

- drag dogs up and down;
- material detection on a cross transport;
- other sensor signals that the real machine gives by itself.

In a simulation test these actions stand in for the physical world. They are part of the test environment, planned beforehand and written in the test steps, the same way a tester at a real machine would place material by hand. They are not deviations from the plan.

Proposal: add a requirement that separates:
1. **Simulation actions:** planned VASIM or PLC actions that replace the physical machine. Allowed, written in the test steps, named in the test results as simulation actions.
2. **Workarounds:** anything not in the plan that is done to get past a problem. Proposed beforehand, applied only after approval, and the result is never a plain pass.

Also separate **input** from **observation**: reading a state from the system under test to check the result (for example a PLC variable that shows the clamp is closed) is observation and is fine. Taking an input value from the system under test is what this requirement forbids.

### Requirement: Test results in documents use the wiki shortcuts
### Requirement: A result with a deviation is written with fixed shortcut lines

(/) (x) (i) (!) (-) are rendered as icons in Confluence and Jira only. PractiTest and Markdown show the characters as text, so the same result reads differently per tool. PractiTest also has its own run statuses, and "passed with conditions" does not exist there.

Counter proposal:
- The status goes into the tool's own status field where there is one (PractiTest run status: Passed, Failed, Blocked, Not Completed, N/A, No Run).
- In free text, the result is written as a word in capitals at the start of the line, the same in every tool: **PASSED**, **FAILED**, **BLOCKED**, **NOT RUN**, followed by **REMARK** or **CONDITION** lines for deviations.
- Confluence pages may add the icon in front of the word, but the word stays.

| Meaning | Word | PractiTest status | Confluence icon (optional) |
| --- | --- | --- | --- |
| Passed | PASSED | Passed | (/) |
| Failed | FAILED | Failed | (x) |
| Not run, with reason | NOT RUN | No Run / N/A | (-) |
| Could not run because of a blocker | BLOCKED | Blocked | (-) |
| Minor remark on a pass | REMARK | Passed + actual results | (i) |
| Serious condition on a pass | CONDITION | Passed + actual results, or Not Completed | (!) |

### Requirement: The four test notes are written in English / Each test note holds one kind of content / The notes are written as files first

Fine for deliverables. See General: the working communication between the tester AI and the tester should be the tester's choice.

---

## Missing

### Requirement: Customer data stays where it belongs
Customer backups and machine data are used locally. The tester AI SHALL NOT copy customer data to shared locations, shares, external services or chat outside the company tools, and SHALL NOT upload it anywhere.

### Requirement: The test environment is handled with care
The tester AI SHALL close applications it started (VACAM, VASIM, TwinCAT) gracefully and in order, SHALL NOT stop processes it did not start, and SHALL NOT delete databases, worktrees or files it did not create without asking the tester. Destructive actions on the environment are always asked first.

### Requirement: Nothing is published without the tester's approval
The tester AI SHALL NOT write to Jira, Confluence or PractiTest, or change a ticket status, without the tester's approval of the exact content. For bulk changes (for example PractiTest imports) it shows a dry run first.

### Requirement: Credentials are never exposed
Tokens and passwords are read from their agreed location and never printed, stored in notes, memory or scripts, or written into a document.

### Requirement: The language of working communication is the tester's choice
The tester AI uses the language the tester asks for in chat and in working documents. Deliverables follow the deliverable rules. (See General.)

### Requirement: The agreed place is defined
The specs refer to "the agreed place" for each note several times, but do not say where that is. Proposal: name it per kind of note (for example test plan and results in Jira, tests in PractiTest, context in Confluence) or refer to a page that does.

---

## Format remark (optional)

The Requirement / SHALL / WHEN-THEN structure works well for an AI to read. For a human review it is long: many scenarios repeat the requirement in other words. A short summary at the top of each page, listing the requirements in one line each, would make the review easier for the VENG testers.
