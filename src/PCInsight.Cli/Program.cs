using System.Text.Json;
using System.Text.Json.Serialization;
using PCInsight.Collectors.Windows;
using PCInsight.Core;
using PCInsight.Engines;

const string Usage = """
PC Insight (experimental)
  pcinsight sensors                              Lista os sensores lidos (admin)
  pcinsight scan [--out arquivo.json]           Diagnostico passivo (somente leitura, Windows)
  pcinsight test <cpu|ram|disk|all> [opcoes]    Benchmark/stress com travas de seguranca
Opcoes de test:
  --authorized            confirmo que esta e uma maquina autorizada
  --consent ENTENDO       consentimento explicito (obrigatorio)
  --minutes N             duracao por motor (padrao 1, maximo da politica 30)
  --max-temp C            limite termico de aborto (padrao 90)
  --sensors               usa LibreHardwareMonitor (requer admin; carrega driver do sensor)
  --allow-no-sensor       permite sem sensor, limitado a 60 s
  --dir CAMINHO           pasta do teste de disco (padrao: pasta temporaria)
  --out arquivo.json      salva o resultado
Sem sensor de temperatura a carga e RECUSADA, a menos que --allow-no-sensor.
""";

var json = new JsonSerializerOptions { WriteIndented = true, Converters = { new JsonStringEnumConverter() } };
if (args.Length == 0 || args[0] is "-h" or "--help") { Console.WriteLine(Usage); return 0; }
string Opt(string name, string? def = null) { int i = Array.IndexOf(args, name); return i >= 0 && i + 1 < args.Length ? args[i + 1] : def ?? ""; }
bool Flag(string name) => Array.IndexOf(args, name) >= 0;

if (args[0] == "sensors")
{
    if (!OperatingSystem.IsWindows()) { Console.Error.WriteLine("sensors requer Windows."); return 2; }
    using var lhm = new LhmSensors();
    if (!lhm.TryOpen()) { Console.Error.WriteLine("Nao foi possivel abrir os sensores (execute como administrador)."); return 3; }
    var all = lhm.ReadAll();
    foreach (var r in all.Where(r => r.Type is "Temperature" or "Clock" or "Power" or "Fan" or "Voltage" or "Load"))
        Console.WriteLine($"{r.Type,-12} {r.Hardware,-32} {r.Name,-28} {(r.Value is float v ? v.ToString("0.#") : "n/d")}");
    // Diagnostics: which prerequisites are missing when CPU temperature is unavailable.
    bool cpuTemp = lhm.ReadCpuTemperatureC() is not null;
    bool admin = new System.Security.Principal.WindowsPrincipal(System.Security.Principal.WindowsIdentity.GetCurrent()).IsInRole(System.Security.Principal.WindowsBuiltInRole.Administrator);
    bool pawnService;
    try { using var k = Microsoft.Win32.Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Services\PawnIO"); pawnService = k is not null; } catch { pawnService = false; }
    Console.WriteLine();
    Console.WriteLine($"[diagnostico] administrador={admin}; servico PawnIO no Windows={(pawnService ? "encontrado" : "NAO encontrado")}; temperatura da CPU={(cpuTemp ? "disponivel" : "indisponivel")}");
    if (!cpuTemp)
        Console.WriteLine(!admin ? "[diagnostico] Execute como administrador."
            : !pawnService ? "[diagnostico] O driver PawnIO nao esta instalado: sensores de CPU Intel nao serao lidos. Veja https://pawnio.eu"
            : "[diagnostico] PawnIO instalado, mas a CPU nao respondeu: reinicie o Windows e rode de novo; se persistir, o modelo pode nao ser suportado.");
    return 0;
}

if (args[0] == "scan")
{
    if (!OperatingSystem.IsWindows()) { Console.Error.WriteLine("scan requer Windows."); return 2; }
    var inv = InventoryCollector.Collect();
    var findings = new List<HealthFinding> { inv.Battery };
    foreach (var d in inv.Disks)
    {
        findings.AddRange(StorageHealthRules.Assess(d.Model, new(d.Health == "Unhealthy" ? false : null, null, d.TemperatureC, d.PowerOnHours,
            d.WearPercent, null, null, null, null, null, null,
            Math.Max(d.ReadLatencyMaxMs ?? 0, d.WriteLatencyMaxMs ?? 0) is var ml && (d.ReadLatencyMaxMs is not null || d.WriteLatencyMaxMs is not null) ? ml : null)));
    }
    bool elevated = new System.Security.Principal.WindowsPrincipal(System.Security.Principal.WindowsIdentity.GetCurrent()).IsInRole(System.Security.Principal.WindowsBuiltInRole.Administrator);
    var report = new { SchemaVersion = "0.2.0", CollectedAtUtc = DateTime.UtcNow, Elevated = elevated, Inventory = inv, Findings = findings,
        Limitations = new[] { "Coleta passiva; nao certifica saude.", "Campo ausente significa indisponivel, nunca zero." }
        .Concat(elevated ? [] : ["Executado sem privilegio de administrador: temperatura, horas ligado e contadores dos discos podem ficar indisponiveis. Execute como administrador."]).ToArray() };
    var text = JsonSerializer.Serialize(report, json);
    var o = Opt("--out"); if (o != "") File.WriteAllText(o, text); else Console.WriteLine(text);
    return 0;
}

if (args[0] == "test" && args.Length >= 2)
{
    var what = args[1];
    if (what is not ("cpu" or "ram" or "disk" or "all")) { Console.WriteLine(Usage); return 2; }
    if (!double.TryParse(Opt("--minutes", "1"), System.Globalization.CultureInfo.InvariantCulture, out var minutes) || minutes <= 0) { Console.Error.WriteLine("--minutes invalido"); return 2; }
    if (!double.TryParse(Opt("--max-temp", "90"), System.Globalization.CultureInfo.InvariantCulture, out var maxTemp)) { Console.Error.WriteLine("--max-temp invalido"); return 2; }
    var policy = new SafetyPolicy { MaxTemperatureC = maxTemp, AllowWithoutSensor = Flag("--allow-no-sensor") };
    var consent = new StressConsent(Opt("--consent") != "", Flag("--authorized"), Opt("--consent"));

    LhmSensors? sensors = null; bool sensorOk = false;
    if (Flag("--sensors") && OperatingSystem.IsWindows())
    {
        sensors = new LhmSensors();
        bool opened = sensors.TryOpen();
        sensorOk = opened && sensors.ReadCpuTemperatureC() is not null;
        if (!sensorOk)
            Console.Error.WriteLine(opened
                ? "Temperatura da CPU indisponivel (GPU/disco sozinhos nao bastam). Veja: pcinsight sensors. O driver do sensor pode estar bloqueado pelo Windows."
                : "Nao foi possivel abrir os sensores (execute como administrador).");
    }
    bool battery = false;
    if (OperatingSystem.IsWindows()) { try { battery = InventoryCollector.Collect().OnBatteryUnplugged; } catch { } }

    var gate = StressGate.Evaluate(policy, consent, sensorOk, TimeSpan.FromMinutes(minutes), battery);
    if (!gate.Allowed)
    {
        Console.Error.WriteLine("RECUSADO: " + string.Join(", ", gate.Reasons));
        (sensors as IDisposable)?.Dispose();
        return 3;
    }

    var results = new List<EngineResult>();
    using var userCancel = new CancellationTokenSource();
    Console.CancelKeyPress += (_, e) => { e.Cancel = true; userCancel.Cancel(); };
    var engines = what == "all" ? new[] { "cpu", "ram", "disk" } : new[] { what };
    foreach (var engine in engines)
    {
        if (userCancel.IsCancellationRequested) break;
        Console.WriteLine($"[{engine}] iniciando (max {gate.EffectiveDuration.TotalSeconds:0}s, limite {policy.MaxTemperatureC:0} C) - Ctrl+C cancela");
        using var guard = new SafetyGuard(policy, sensorOk ? sensors : null, gate.EffectiveDuration, userCancel.Token);
        guard.Start();
        EngineResult r;
        switch (engine)
        {
            case "cpu": r = CpuEngine.Run(Environment.ProcessorCount, guard, gate.EffectiveDuration); break;
            case "ram":
                double availMiB = OperatingSystem.IsWindows() && InventoryCollector.Collect().RamAvailableMiB is double fm ? fm
                    : GC.GetGCMemoryInfo().TotalAvailableMemoryBytes / 1048576.0 * 0.5; // fora do Windows: estimativa conservadora
                long budget = MemoryEngine.BudgetBytes(availMiB, policy);
                r = MemoryEngine.Run(budget, guard, passes: 1); break;
            default:
                var dir = Opt("--dir", Path.GetTempPath());
                var drive = new DriveInfo(Path.GetPathRoot(Path.GetFullPath(dir))!);
                long size = Math.Min(1L << 30, DiskEngine.MaxTestBytes(drive.AvailableFreeSpace, drive.TotalSize, policy));
                r = DiskEngine.Run(dir, size, guard, policy); break;
        }
        results.Add(r);
        Console.WriteLine($"[{engine}] {r.Outcome} reason={r.AbortReason} errors={r.VerificationErrors} elapsed={r.Elapsed.TotalSeconds:0.0}s");
        foreach (var m in r.Measurements) Console.WriteLine($"    {m.Id}: {(m.Value is double v ? v.ToString(v < 100 ? "N3" : "N1") : m.State.ToString())} {m.Unit}");
    }
    (sensors as IDisposable)?.Dispose();
    var outPath = Opt("--out");
    if (outPath != "") File.WriteAllText(outPath, JsonSerializer.Serialize(new { SchemaVersion = "0.2.0", Results = results }, json));
    return results.Any(r => r.VerificationErrors > 0) ? 4 : results.All(r => r.Outcome == RunOutcome.Completed) ? 0 : 1;
}
Console.WriteLine(Usage); return 2;
