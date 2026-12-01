# Freshly Task Dependency Map

Use this as a default dependency guide, not as a mandate to create every task at once.

1. Repository audit and environment baseline
2. Database schema + migration design
3. Executable migrations + database verification
4. Backend foundations + API contract alignment
5. Backend domain slices (auth/household/inventory/transactions/expiry)
6. AI service contract and implementation
7. Web and Android integration after their required API contracts are stable
8. Cross-platform integration and QA

Potential parallel work:
- Web and Flutter UI work may proceed in parallel once API contracts and shared domain behavior are stable.
- AI service implementation may proceed independently if its internal contract is agreed.
- QA can prepare test plans while implementation proceeds, but integration verdicts require completed builds.

Do not parallelize:
- Competing edits to the same migration sequence.
- Backend and clients when the endpoint contract is still changing.
- Multiple agents editing root configs, lockfiles, or shared OpenAPI files at once.
