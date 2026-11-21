/// Where the session facts reader's events go (a seam: tests record them; `OSLogAgentSessionFactsLog` in the app).
protocol AgentSessionFactsLogging: Sendable {
    func record(_ event: AgentSessionFactsEvent)
}
