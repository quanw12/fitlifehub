using Microsoft.AspNetCore.Mvc;

namespace FitLifeHub.App.Controllers;

public class HomeController : Controller
{
    public IActionResult Index() => View();
}
