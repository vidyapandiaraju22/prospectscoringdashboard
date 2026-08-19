# =====================================================================
# Prospect scoring dashboard
# Rubric = "Scoring model" tab of Draft_scoring_model.xlsx
#
# Run: open in RStudio, click "Run App" (or shiny::runApp()).
# Install once: install.packages(c("shiny", "ggplot2", "readxl"))
#
# The only two things you normally edit are WEIGHTS and TIERS below.
# Point values live in the spreadsheet — edit them there and reload.
# =====================================================================

library(shiny)
library(ggplot2)

# ---- Configuration --------------------------------------------------

# Path to the workbook. If it is not found, the embedded copy of the
# rubric (RUBRIC_FALLBACK, below) is used instead.
RUBRIC_XLSX  <- "Draft_scoring_model.xlsx"
RUBRIC_SHEET <- "Scoring model "   # note: trailing space in the tab name

WEIGHTS <- c(
  "Call volume"       = 5,
  "Menu architecture" = 4,
  "Service model"     = 4,
  "Trigger"           = 3,
  "Tech stack fit"    = 3,
  "Unit count"        = 2
)

# Cutoffs are placeholders — set them to whatever your pipeline needs.
TIERS <- data.frame(
  floor = c(80, 65, 50, 0),
  label = c("Tier 1 — pursue now",
            "Tier 2 — qualify further",
            "Tier 3 — nurture",
            "Below bar — deprioritize"),
  stringsAsFactors = FALSE
)

# ---- Rubric ---------------------------------------------------------

RUBRIC_FALLBACK <- data.frame(
  dimension = c(rep("Call volume", 5), rep("Menu architecture", 5),
                rep("Service model", 4), rep("Trigger", 4),
                rep("Tech stack fit", 5), rep("Unit count", 4)),
  option = c(
    "Very high - 1,200+/mo/location", "High - 800-1,200/mo",
    "Moderate - 500-800/mo", "Low - 400-500/mo", "Very low - under 400/mo",
    "Standardized bounded - agent resolves an item in 3-4 attributes",
    "Bounded build your own - deep but fully enumerated",
    "Fixed menu, light mods", "Composed / chef driven",
    "Multiple simultaneous menus",
    "Ordering + catering", "Ordering only", "Answering + catering",
    "Answering only",
    "Incumbent AI churn -- call them, an AI answers",
    "SSS down + catering push", "Competitor nearby - call two neighbours",
    "None found",
    "Toast", "Adora", "FoodTec", "Square", "Other / unknown",
    "25+", "10 - 24", "3 - 9", "1 - 2"
  ),
  points = c(10, 8, 5, 2, 0,
             10, 8, 6, 3, 1,
             10, 8, 6, 3,
             10, 8, 6, 0,
             10, 10, 6, 3, 0,
             10, 8, 5, 2),
  stringsAsFactors = FALSE
)

load_rubric <- function(path = RUBRIC_XLSX, sheet = RUBRIC_SHEET) {
  if (!file.exists(path) || !requireNamespace("readxl", quietly = TRUE)) {
    attr(RUBRIC_FALLBACK, "source") <- "embedded copy (workbook not found)"
    return(RUBRIC_FALLBACK)
  }
  raw <- as.data.frame(readxl::read_excel(path, sheet = sheet))
  raw <- raw[, 1:3]
  names(raw) <- c("dimension", "option", "points")
  raw <- raw[!is.na(raw$option), ]
  # Carry the dimension label down its block of options.
  for (i in seq_len(nrow(raw))) {
    if (is.na(raw$dimension[i]) && i > 1) raw$dimension[i] <- raw$dimension[i - 1]
  }
  raw$dimension <- trimws(raw$dimension)
  raw$option    <- trimws(raw$option)
  raw$points    <- as.numeric(raw$points)
  attr(raw, "source") <- basename(path)
  raw
}

RUBRIC <- load_rubric()
DIMS   <- intersect(unique(RUBRIC$dimension), names(WEIGHTS))
id_of  <- function(x) paste0("d_", gsub("[^A-Za-z0-9]", "_", x))

choices_for <- function(d) {
  block <- RUBRIC[RUBRIC$dimension == d, ]
  setNames(block$option, sprintf("%s  (%g)", block$option, block$points))
}

points_for <- function(d, opt) {
  p <- RUBRIC$points[RUBRIC$dimension == d & RUBRIC$option == opt]
  if (length(p) == 0) 0 else p[1]
}

tier_for <- function(pct) TIERS$label[which(pct >= TIERS$floor)[1]]

# ---- UI -------------------------------------------------------------

ui <- fluidPage(
  theme = if (requireNamespace("bslib", quietly = TRUE)) bslib::bs_theme(version = 5),
  titlePanel("Prospect scoring model"),
  sidebarLayout(
    sidebarPanel(
      width = 4,
      textInput("prospect", "Prospect", placeholder = "Brand name"),
      lapply(DIMS, function(d) {
        selectInput(id_of(d), d, choices = choices_for(d))
      }),
      tags$details(
        tags$summary("Weights"),
        lapply(DIMS, function(d) {
          numericInput(paste0("w_", id_of(d)), d,
                       value = WEIGHTS[[d]], min = 0, max = 10, step = 1)
        })
      ),
      tags$hr(),
      actionButton("add", "Add to list", class = "btn-primary"),
      downloadButton("dl", "Download CSV"),
      tags$p(tags$small(sprintf("Rubric: %s", attr(RUBRIC, "source"))),
             style = "margin-top:1rem;color:#666")
    ),
    mainPanel(
      width = 8,
      uiOutput("headline"),
      plotOutput("contrib", height = "260px"),
      tags$h5("Breakdown"),
      tableOutput("breakdown"),
      tags$h5("Scored prospects"),
      tableOutput("saved")
    )
  )
)

# ---- Server ---------------------------------------------------------

server <- function(input, output, session) {

  scored <- reactive({
    rows <- lapply(DIMS, function(d) {
      opt <- input[[id_of(d)]]
      req(opt)
      w <- input[[paste0("w_", id_of(d))]]
      if (is.null(w) || is.na(w)) w <- 0        # blank weight box = ignore dimension
      pts <- points_for(d, opt)
      data.frame(Dimension = d, Selection = opt, Points = pts,
                 Weight = w, Weighted = pts * w, Max = 10 * w,
                 stringsAsFactors = FALSE)
    })
    do.call(rbind, rows)
  })

  totals <- reactive({
    s <- scored()
    list(weighted = sum(s$Weighted),
         max      = sum(s$Max),
         pct      = if (sum(s$Max) > 0) 100 * sum(s$Weighted) / sum(s$Max) else 0)
  })

  output$headline <- renderUI({
    t <- totals()
    div(
      style = "padding:1rem 0;",
      span(sprintf("%g / %g", t$weighted, t$max),
           style = "font-size:2.6rem;font-weight:600;"),
      span(sprintf("  %.0f%%", t$pct),
           style = "font-size:1.4rem;color:#666;margin-left:.5rem;"),
      div(tier_for(t$pct), style = "font-size:1.1rem;margin-top:.25rem;")
    )
  })

  output$contrib <- renderPlot({
    s <- scored()
    s$Dimension <- factor(s$Dimension, levels = rev(DIMS))
    ggplot(s, aes(y = Dimension)) +
      geom_col(aes(x = Max), fill = "grey88", width = .6) +
      geom_col(aes(x = Weighted), fill = "#2c5f7c", width = .6) +
      geom_text(aes(x = Max, label = sprintf(" %g/%g", Weighted, Max)),
                hjust = 0, size = 3.4, colour = "#444") +
      scale_x_continuous(expand = expansion(mult = c(0, .18))) +
      labs(x = "Weighted points", y = NULL) +
      theme_minimal(base_size = 12) +
      theme(panel.grid.major.y = element_blank())
  })

  output$breakdown <- renderTable({
    s <- scored()
    s[, c("Dimension", "Selection", "Points", "Weight", "Weighted", "Max")]
  }, digits = 0)

  store <- reactiveVal(NULL)

  observeEvent(input$add, {
    s <- scored(); t <- totals()
    wide <- as.data.frame(c(
      list(Prospect = if (nzchar(input$prospect)) input$prospect else "(unnamed)"),
      setNames(as.list(s$Selection), s$Dimension),
      list(Score = t$weighted, Pct = round(t$pct), Tier = tier_for(t$pct))
    ), check.names = FALSE, stringsAsFactors = FALSE)
    store(rbind(store(), wide))
  })

  output$saved <- renderTable({
    req(store())
    store()[order(-store()$Score), ]
  }, digits = 0)

  output$dl <- downloadHandler(
    filename = function() sprintf("scored_prospects_%s.csv", Sys.Date()),
    content  = function(file) write.csv(store(), file, row.names = FALSE)
  )
}

shinyApp(ui, server)
