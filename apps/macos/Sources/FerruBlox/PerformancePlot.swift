import Charts
import FerruPlatform
import SwiftUI

enum LabMetric: CaseIterable {
    case cpu, memory
    func name(_ language: AppLanguage) -> String {
        self == .cpu ? "CPU" : language.text("Memoria residente", "Resident memory")
    }
    var unit: String { self == .cpu ? "%" : "MiB" }

    func number(_ point: PerformanceEngine.Point) -> Double? {
        self == .cpu ? point.cpu_percent : point.rss_bytes.map { Double($0) / 1_048_576 }
    }
}

struct LabSeries {
    let label: String
    let points: [PerformanceEngine.Point]
}

struct PerformancePlot: View {
    let language: AppLanguage
    let metric: LabMetric
    let series: [LabSeries]
    @Environment(\.fluent) private var ink

    private struct Mark: Identifiable {
        let id: String
        let label: String
        let segment: String
        let second: Double
        let value: Double
    }

    var body: some View {
        let marks = series.flatMap { source in
            var segment = 0
            return source.points.compactMap { point -> Mark? in
                guard let value = metric.number(point) else { segment += 1; return nil }
                return Mark(id: source.label + String(point.monotonic_ns), label: source.label,
                            segment: source.label + String(segment),
                            second: Double(point.monotonic_ns) / 1e9, value: value)
            }
        }
        if marks.isEmpty {
            FluentEmpty(text: language.text("Esperando muestras de esta métrica.", "Waiting for samples of this metric."),
                        symbol: "chart.xyaxis.line")
                .fluentSurface(ink.field, border: ink.border)
        } else {
            Chart(marks) { mark in
                LineMark(x: .value("s", mark.second), y: .value(metric.unit, mark.value),
                         series: .value("Series", mark.segment))
                    .foregroundStyle(by: .value("Series", mark.label))
                    .lineStyle(StrokeStyle(lineWidth: 1.7, dash: mark.label == "B" ? [4, 2] : []))
                if marks.count <= 8 {
                    PointMark(x: .value("s", mark.second), y: .value(metric.unit, mark.value))
                        .foregroundStyle(by: .value("Series", mark.label))
                }
            }
            .chartForegroundStyleScale(range: [ink.accent, ink.comparison])
            .chartLegend(series.count > 1 ? .visible : .hidden)
            .chartXAxisLabel(language.text("Tiempo (s)", "Time (s)"))
            .chartYAxisLabel(metric.unit)
            .frame(height: series.count > 1 ? 158 : 112)
            .accessibilityLabel(metric.name(language))
            .accessibilityIdentifier("perf.chart")
        }
    }
}
