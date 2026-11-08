using FitLifeHub.App.Data;
using FitLifeHub.App.Repositories;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllersWithViews();
builder.Services.AddSingleton<ISqlDb>(sp => new SqlDb(
    sp.GetRequiredService<IConfiguration>().GetConnectionString("FitLifeHub")!));
builder.Services.AddScoped<ChiNhanhRepository>();
builder.Services.AddScoped<NhanSuRepository>();
builder.Services.AddScoped<TonKhoRepository>();
builder.Services.AddScoped<HoaHongRepository>();

var app = builder.Build();

app.UseStaticFiles();
app.UseRouting();
app.MapDefaultControllerRoute();

app.Run();
