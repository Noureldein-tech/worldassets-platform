/* ==========================================================================
   WorldAssets Interactive JavaScript Application Engine
   Features: Multilingual Translate Dictionary, Mobile Phone Demo SPA Simulator,
   Onboarding Screenshot carousel, and Theme Toggles.
   ========================================================================== */

// --------------------------------------------------------------------------
// 1. Language Translation Database & Copy Dictionary
// --------------------------------------------------------------------------
const translations = {
    ar: {
        // Navbar
        "tagline": "نظام إدارة الأصول الثابتة والمحاسبة الذكي",
        "nav-features": "الميزات",
        "nav-how": "كيف يعمل",
        "nav-demo": "الديمو التفاعلي",
        "nav-industries": "القطاعات",
        "nav-pricing": "الأسعار",
        "nav-faq": "الأسئلة الشائعة",
        "nav-cta": "طلب ديمو تجريبي",

        // Hero Section
        "hero-badge-text": " إدارة الأصول بالذكاء الاصطناعي",
        "hero-title-part1": "تتبع، وأدر،",
        "hero-title-part2": "واحمِ",
        "hero-title-part3": "كل أصل من أصولك.",
        "hero-desc-text": "التطبيق الميداني المتكامل الأقوى لإدخال وجرد وتتبع الأصول الثابتة والمادية في الوقت الفعلي، مدعوماً بذكاء اصطناعي، ومسح الـ QR، وأتمتة إجراءات الصيانة.",
        "hero-cta-demo": "جرب الديمو المباشر",
        "hero-cta-explore": "اكتشف الميزات",
        "trust-text-label": "موضع ثقة أكثر من 500 شركة حول العالم",

        // Main Features Quick bar
        "qf-qr": "مسح كود QR سريع",
        "qf-gps": "تتبع المواقع GPS",
        "qf-maint": "إدارة الصيانة",
        "qf-ai": "رؤى وتنبيهات الذكاء الاصطناعي",
        "qf-reports": "تقارير وتحليلات",
        "qf-offline": "العمل بدون إنترنت",

        // Showcase Tabs
        "feat-title": "كل ما تحتاجه في تطبيق واحد",
        "feat-subtitle": "قرارات أذكى، وتكاليف أقل، وسرعة فائقة في عمليات الجرد الميدانية للعهد والأجهزة.",
        "sh-tab1": "الأصول",
        "sh-tab2": "التفاصيل",
        "sh-tab3": "الـ QR",
        "sh-tab4": "الصيانة",
        "sh-tab5": "رؤى ذكية",

        // Tab Contents Details
        "tab1-title": "تتبع وإدارة جميع الأصول الثابتة",
        "tab1-desc": "دليل مركزي متكامل وسريع لجميع أصول شركتك. أضف، وصنف، وابحث في الآلات والسيارات والمباني والأجهزة بلمح البصر.",
        "tab1-b1": "تصنيف وتسمية سريعة للأصول الفردية.",
        "tab1-b2": "تحديث فوري للحالة (نشط، تحت الصيانة، خارج الخدمة).",
        "tab1-b3": "تتبع دقيق للعهد والموظفين المسؤولين والمدن.",

        "tab2-title": "تفاصيل مالية متكاملة للأصل",
        "tab2-desc": "راقب تكاليف الأصول وقيمتها الدفترية والاهلاكات أولاً بأول. وثق عمليات الشراء وسعر الخردة وفترات الضمان في سجل مالي معتمد.",
        "tab2-b1": "تسجيل تكلفة الأصل، وقيمة الخردة، وتاريخ الشراء.",
        "tab2-b2": "حساب تلقائي فوري لصافي القيمة الدفترية بناء على العمر.",
        "tab2-b3": "إمكانية إرفاق الفواتير والضمانات مع ملف الأصل.",

        "tab3-title": "جرد سريع وسلس بمسح الـ QR",
        "tab3-desc": "وداعاً للجداول الورقية التقليدية. استخدم كاميرا هاتفك لمسح الكود الملصق على أجهزتك للتحقق من وجودها وتحديث مواقعها الجغرافية فوراً.",
        "tab3-b1": "توليد أكواد QR فريدة وجاهزة للطباعة لكل أصل.",
        "tab3-b2": "تحديث جرد الأصول ميدانياً دون معاملات ورقية مكررة.",
        "tab3-b3": "تأكيد فوري للعهدة والموقع الجغرافي للموظف.",

        "tab4-title": "سجلات وجداول صيانة وقائية",
        "tab4-desc": "وداعاً لأعطال المعدات المفاجئة وتوقف خطوط الإنتاج. أضف تذاكر صيانة، وعين الفنيين المسؤولين، وتابع مواعيد الفحص الدوري مباشرة من التطبيق.",
        "tab4-b1": "جدولة التنبيهات الدورية لتنظيف ومعايرة المعدات.",
        "tab4-b2": "تعيين المهنيين ومتابعة كلفة الصيانة لكل أصل.",
        "tab4-b3": "تقارير الصيانة والتكاليف التراكمية التاريخية للأصل.",

        "tab5-title": "تنبيهات ورؤى الذكاء الاصطناعي",
        "tab5-desc": "اتخذ قرارات مالية صائبة ومدعومة بالبيانات الحية. يتنبأ نظامنا الذكي بالأعطال المحتملة ويوجهك لأفضل فترات الإهلاك الضريبية والمالية.",
        "tab5-b1": "تقديرات ذكية لتآكل الأجزاء والقطع بناء على الاستخدام.",
        "tab5-b2": "تحسين دورة شراء الأصول الجديدة (CapEx) للشركة.",
        "tab5-b3": "تنبيهات مبكرة حول مواعيد إهلاك الأصول ضريبياً.",

        "sd-title": "قرارات أذكى، كفاءة أعلى، تكلفة أقل",
        "sd-b1": "تقليل أعطال الأصول",
        "sd-b2": "إطالة عمر الأصول",
        "sd-b3": "خفض نفقات الصيانة",
        "sd-b4": "دقة تتبع بنسبة 100%",

        // Metrics Ribbon
        "rib-label-maint": "تكاليف صيانة أقل",
        "rib-sub-maint": "الحد من الأعطال المفاجئة للآلات والمعدات",
        "rib-label-audit": "جرد أسرع للأصول",
        "rib-sub-audit": "وفر الوقت بمسح الـ QR وموبايل الفنيين",
        "rib-label-accuracy": "دقة التتبع والمراقبة",
        "rib-sub-accuracy": "بيانات دقيقة ومحدثة في الوقت الفعلي",
        "rib-security": "أمان البيانات والعهد",
        "rib-sub-security": "سجلات آمنة ومحفوظة سحابياً بالكامل",

        // App Screenshots Gallery
        "screens-title": "واجهات وتصميمات الهاتف الفائقة",
        "screens-desc": "شاهد لقطات شاشة حية من تطبيق الهاتف المخصص للتحقق والتدقيق الميداني والتحليلات البصرية.",
        "screen1-tag": "جرد الأصول الذكي",
        "screen1-title": "قاعدة بيانات الأصول الثابتة المباشرة",
        "screen1-desc": "أضف الأصول، وحدد التصنيفات، وسجل التكلفة والمواقع في ثوانٍ. تدعم قاعدة بياناتنا المحلية (Hive) العمل بالكامل أوفلاين مع المزامنة التلقائية عند الاتصال بالشبكة.",
        "screen1-b1-title": "العمل أوفلاين:",
        "screen1-b1-desc": "سجل كافة حركات الأصول وصيانتها حتى لو كنت داخل مصانع أو طوابق سفلية معزولة.",
        "screen1-b2-title": "التصنيفات الشاملة:",
        "screen1-b2-desc": "رتب ممتلكاتك إلى آلات، إلكترونيات، عقارات، سيارات، أو حتى أصول غير ملموسة.",
        "screen2-tag": "محرك التدقيق بالـ QR",
        "screen2-title": "مسح وتدقيق الأجهزة الميدانية",
        "screen2-desc": "استفد من كاميرا الجوال لمسح باركود الأصل للتحقق من العهدة وتحديث حالته. ينهي التطبيق فوضى السجلات الورقية ويسرع عمليات المطابقة السنوية بشكل مذهل.",
        "screen2-b1-title": "جرد فوري وسهل:",
        "screen2-b1-desc": "امسح الكود الملصق على الآلة وسجل الفحص في ثوانٍ.",
        "screen2-b2-title": "الحماية والتوثيق:",
        "screen2-b2-desc": "سجل إحداثيات موقع المسح لتوثيق أن الجرد قد تم بشكل فعلي في موقعه.",
        "screen3-tag": "تقارير مالية وتنبؤية",
        "screen3-title": "حساب الإهلاكات والتحليلات الضريبية",
        "screen3-desc": "احصل على رسوم بيانية توضح القيمة الإجمالية لأصولك، ومجموع الإهلاكات المتراكمة، وصافي قيمتها الدفترية المتبقية. قم بتصدير تقارير محاسبية معتمدة بصيغة PDF بنقرة واحدة.",
        "screen3-b1-title": "تقارير مرئية:",
        "screen3-b1-desc": "رسوم بيانية رائعة تعرض انخفاض قيم الأصول وفرص التوفير الضريبي.",
        "screen3-b2-title": "التوافق المحاسبي:",
        "screen3-b2-desc": "تطبيق المعايير المالية المحاسبية القياسية مثل المعيار الدولي IAS 16.",
        "screen4-tag": "الصيانة الوقائية",
        "screen4-title": "جدولة الصيانات وتذاكر الفحص",
        "screen4-desc": "قم بجدولة عمليات الفحص والمعايرة الدورية لأي معدة لإطالة عمرها الافتراضي ومنع التوقف المفاجئ. احتفظ بكافة تقارير الفنيين في مكان واحد.",
        "screen4-b1-title": "جدولة دورية:",
        "screen4-b1-desc": "عين التذكيرات لتنظيف ومعايرة وفحص الأجهزة والمعدات.",
        "screen4-b2-title": "سجلات العمل:",
        "screen4-b2-desc": "عين الفنيين المسؤولين، وسجل التكاليف، وتابع تاريخ الصيانة للأصل.",
        "screen5-tag": "مستودع المستندات",
        "screen5-title": "إدارة ملفات ومستندات الأصول",
        "screen5-desc": "احفظ شهادات الضمان، وفواتير الشراء، وتقارير الصيانة، وكتيبات التشغيل مباشرة في المستودع الرقمي للأصل. لا تفقد المستندات التنظيمية والمالية الهامة بعد اليوم.",
        "screen5-b1-title": "الضمانات والكتيبات:",
        "screen5-b1-desc": "أرفق وثائق PDF أو صور الفواتير ببطاقة الأصل مباشرة.",
        "screen5-b2-title": "المزامنة السحابية:",
        "screen5-b2-desc": "احفظ الملفات محلياً للرجوع إليها بدون إنترنت، مع نسخ احتياطي تلقائي مشفر في السحابة.",
        "screen6-tag": "تقارير تنفيذية",
        "screen6-title": "التقارير المالية والامتثال الضريبي",
        "screen6-desc": "قم بإصدار تقارير الإهلاك الضريبي وسجل الأصول التفصيلي في ثوانٍ معدودة. قم بتصدير جداول Excel وتقارير PDF جاهزة للطباعة والتدقيق المالي.",
        "screen6-b1-title": "معايير محاسبية دولية:",
        "screen6-b1-desc": "يتطابق بالكامل مع السياسات المحاسبية الدولية ومتطلبات المراجعين الماليين.",
        "screen6-b2-title": "تصدير بنقرة واحدة:",
        "screen6-b2-desc": "قم بتجميع دفاتر الأصول الشاملة وإرسالها بالبريد الإلكتروني مباشرة من التطبيق.",



        // Industries Section
        "ind-title": "القطاعات التي نخدمها",
        "ind-desc": "يوفر WorldAssets بنية تحتية محاسبية وتدقيقية متطورة تتماشى مع متطلبات قطاعات الأعمال المختلفة.",
        "industry-mfg": "التصنيع والمصانع",
        "ind-mfg-desc": "تتبع ماكينات المصانع وخطوط الإنتاج، وجدول فترات المعايرة، واحسب الإهلاك لتجنب توقف التصنيع المفاجئ.",
        "industry-wh": "المستودعات والخدمات اللوجستية",
        "ind-wh-desc": "أدر أسطول سيارات النقل ورافعات البضائع والشاحنات، واستخدم مسح الـ QR لضبط حركة المخازن.",
        "industry-health": "الرعاية الصحية والمستشفيات",
        "ind-health-desc": "تتبع الأجهزة الطبية الباهظة وأسرة المستشفيات، ووثق فترات التعقيم وسجلات السلامة والضمان بكفاءة.",
        "industry-const": "البناء والمقاولات",
        "ind-const-desc": "نسق حركة الرافعات والمعدات والمعدات الثقيلة عبر مواقع البناء المختلفة، ووثق عهدة العمال إلكترونياً.",
        "industry-edu": "التعليم والجامعات",
        "ind-edu-desc": "تتبع أجهزة الكمبيوتر والمختبرات والأثاث والكتب والمنشآت التعليمية التابعة للمدارس والجامعات.",
        "industry-gov": "المؤسسات الحكومية",
        "ind-gov-desc": "تتبع ممتلكات البلديات وأجهزة المكاتب الحكومية وسيارات الخدمة مع الحفاظ على سجلات تدقيق بالغة الدقة والأمان.",

        // Integrations
        "int-title": "تكامل تام ومزامنة سهلة",
        "int-desc": "يتكامل نظام WorldAssets مع كبرى الأنظمة المحاسبية وقواعد البيانات وموفري الحوسبة السحابية.",

        // Pricing Section
        "pr-title": "خطط أسعار واضحة وبسيطة",
        "pr-desc": "اختر الخطة المناسبة لحجم أعمالك. وفر حتى 20% عند اختيار الفوترة السنوية.",
        "pr-monthly": "شهرياً",
        "pr-yearly": "سنوياً (وفر 20%)",
        "p1-name": "الباقة الأساسية",
        "p1-desc": "مناسبة للشركات الناشئة لضبط وجرد أصولهم الثابتة بكفاءة.",
        "p1-f1": "تتبع حتى 250 أصل ثابت",
        "p1-f2": "2 حساب للمشرفين والموظفين",
        "p1-f3": "مسح أكواد QR الأساسي",
        "p1-f4": "حساب الإهلاك بالقسط الثابت فقط",
        "p1-f5": "التنبؤ بالأعطال بالذكاء الاصطناعي",
        "p1-f6": "تكامل مخصص مع أنظمة ERP",
        "pr-btn-start": "ابدأ الفترة التجريبية",
        "p2-name": "باقة المحترفين",
        "p2-desc": "مثالية للشركات المتوسطة والمصانع ومقدمي الخدمات اللوجستية.",
        "p2-f1": "تتبع حتى 2000 أصل ثابت",
        "p2-f2": "10 حسابات للموظفين والعهد",
        "p2-f3": "مسح QR متطور وتتبع بالـ GPS",
        "p2-f4": "كافة طرق حساب إهلاكات الأصول",
        "p2-f5": "التنبؤ بالأعطال بالذكاء الاصطناعي",
        "p2-f6": "ربط مخصص مع أنظمة ERP",
        "pr-popular": "الأكثر طلباً",
        "p3-name": "باقة الشركات الكبرى",
        "p3-desc": "مصممة للتحقق والامتثال والمزامنة المحاسبية على أوسع نطاق.",
        "p3-contact": "مخصص",
        "p3-f1": "عدد غير محدود من الأصول الثابتة",
        "p3-f2": "حسابات موظفين وفنيين غير محدودة",
        "p3-f3": "خوادم مخصصة للتتبع الجغرافي",
        "p3-f4": "سجلات متوافقة مع معايير IFRS / GAAP",
        "p3-f5": "التحليلات التنبؤية الكاملة للأعطال",
        "p3-f6": "ربط برمجي كامل REST APIs & ERPs",
        "pr-btn-contact": "تواصل مع المبيعات",

        // FAQ Section
        "faq-title": "الأسئلة الشائعة",
        "faq-desc": "إجابات على الأسئلة الأكثر شيوعاً حول المحاسبة وتطبيق الموبايل والأمان.",
        "faq-q1": "كيف يعمل حاسب إهلاك الأصول التلقائي؟",
        "faq-a1": "يعتمد المحرك على مدخلاتك المحاسبية (التكلفة الأساسية، قيمة الخردة المحتملة، والعمر الافتراضي بالسنوات). يقوم بحساب القسط الثابت أو المتناقص دورياً وتوليد جدول كامل للمدفوعات المتوقعة لسهولة تسجيل القيود اليومية.",
        "faq-q2": "هل يعمل تطبيق الجوال بدون الاتصال بالإنترنت؟",
        "faq-a2": "نعم، يتم تخزين كافة البيانات محلياً على الهاتف بواسطة محرك Hive السريع. يمكن للفنيين مسح الأصول وتسجيل الفحص بدون شبكة، وسيقوم التطبيق برفع البيانات ومزامنتها بمجرد الاتصال بالإنترنت.",
        "faq-q3": "كيف ننشئ ملصقات كود QR للأجهزة والمعدات؟",
        "faq-a3": "عند تسجيل أي أصل على لوحة التحكم، يقوم النظام بتوليد رمز QR فريد ومشفر للأصل. يمكنك تصدير الملف كـ PDF وطباعة الملصقات مباشرة ولصقها على الأصول للبدء في تتبعها بالهاتف.",
        "faq-q4": "هل بيانات الأصول والمخزون لدينا آمنة ومشفرة؟",
        "faq-a4": "بكل تأكيد، نستخدم تشفير AES-256 لحماية قواعد البيانات وتأمين الاتصالات عبر HTTPS. كما تدعم منصتنا مصادقة Firebase لتقييد صلاحيات الدخول والتأكد من أمان السجلات المالية والعهد.",

        // Final CTA
        "cta-sec-title": "هل أنت جاهز لتنظيم وإدارة أصولك بذكاء؟",
        "cta-sec-desc": "انضم الآن لمئات الشركات التي تستخدم WorldAssets لتبسيط الجرد الميداني وتوفير نفقات الصيانة وأتمتة المحاسبة.",
        "cta-sales": "اتصل بالمبيعات",
        "cta-f1": "سهل الاستخدام",
        "cta-f2": "إعداد سريع",
        "cta-f3": "دعم فني 24/7",

        // Footer
        "foot-col1": "المنتج",
        "foot-updates": "التحديثات",
        "foot-col2": "الشركة",
        "foot-about": "من نحن",
        "foot-careers": "الوظائف",
        "foot-blog": "المدونة",
        "foot-contact": "اتصل بنا",
        "foot-col3": "الموارد",
        "foot-docs": "وثائق المساعدة",
        "foot-help": "مركز المساعدة",
        "foot-security": "الأمان",
        "foot-terms": "شروط الخدمة",
        "foot-privacy": "سياسة الخصوصية",

        // Internal Mobile Demo App Copy
        "overview": "ملخص عام",
        "total_assets_label": "إجمالي الأصول",
        "net_book_value": "صافي قيمة الأصول",
        "w-dash-cost": "التكلفة الإجمالية للأصول",
        "w-status-active": "نشط وعامل",
        "w-status-maint": "تحت الصيانة",
        "w-status-disposed": "مستبعد / تالف",
        "assets_nav": "الأصول",
        "w-dash-quick-log": "سجل فحص المحرك المباشر",
        "diag-init": "تم تحميل قاعدة بيانات التطبيق بنجاح. تم تمثيل 5 أصول ثابتة.",
        "diag-check": "تم إجراء فحص وحساب الإهلاك بالقسط الثابت للأصول الحالية.",
        "w-assets-search-ph": "ابحث في الأصول الميدانية...",
        "w-filter-all": "الجميع",
        "cat-machinery": "آلات ومعدات",
        "cat-vehicles": "سيارات ومركبات",
        "cat-it": "إلكترونيات وكمبيوتر",
        "cat-buildings": "عقارات ومباني",
        "lbl-name": "اسم الأصل الميداني",
        "ph-name": "مثال: سيارة نقل بضائع",
        "lbl-cat": "التصنيف المحاسبي للأصل",
        "lbl-cost": "التكلفة ($)",
        "ph-cost": "تكلفة الشراء",
        "lbl-salvage": "الخردة ($)",
        "ph-salvage": "سعر الخردة المتوقع",
        "lbl-life": "العمر (سنة)",
        "ph-life": "العمر الافتراضي",
        "lbl-status": "الحالة",
        "btn-register": "حفظ وتسجيل الأصل",
        "w-reg-title": "تسجيل أصل ثابت جديد",
        "w-dep-title": "محرك حساب الإهلاك",
        "lbl-select-asset": "اختر الأصل للحساب",
        "lbl-dep-method": "طريقة الإهلاك المعتمدة",
        "method-sl": "طريقة القسط الثابت",
        "method-dd": "الرصيد المتناقص المزدوج",
        "btn-calculate": "تشغيل توقعات الإهلاك",
        "lbl-schedule-results": "جدول توقعات الإهلاك المحاسبي",
        "msg-select-asset": "اختر أصلاً واضغط على تشغيل التوقعات لمشاهدة التفاصيل المحدثة.",

        // Slides placeholders
        "demo-title": "لوحة التحكم",
        "demo-overview": "ملخص عام",
        "demo-total-assets": "إجمالي الأصول",
        "demo-maintenance": "تحت الصيانة",
        "demo-total-val": "صافي قيمة الأصول",
        "demo-total": "الإجمالي",
        "demo-good": "ممتاز (85%)",
        "demo-active": "نشط (10%)",
        "demo-in-maint": "صيانة (3%)",
        "demo-offline": "مستبعد (2%)",
        "demo-recent-alerts": "التنبيهات الأخيرة",
        "demo-view-all": "عرض الكل",
        "demo-alert1-title": "موعد فحص دوري",
        "demo-alert1-sub": "المولد رقم #12",
        "demo-alert1-time": "متبقي يومين",
        "demo-alert2-title": "حالة منخفضة",
        "demo-alert2-sub": "مكيف مكتب 5",
        "demo-alert2-time": "متبقي 5 أيام",
        "demo-title-assets": "الأصول",
        "placeholder-search": "ابحث عن الأصول...",
        "demo-title-details": "تفاصيل الأصل",
        "demo-cost": "التكلفة الأساسية",
        "demo-salvage": "قيمة الخردة",
        "demo-life": "العمر المحاسبي",
        "demo-purchased": "تاريخ الشراء",
        "demo-net-value": "صافي القيمة",
        "demo-btn-maint": "تسجيل صيانة للأصل",
        "demo-title-scan": "امسح الكود QR",
        "demo-scan-help": "قم بمحاذاة كود QR للأصل داخل المربع",
        "demo-scanning": "جاري التحقق من كود الآلة الممسوح...",
        "demo-title-maint": "جدول الصيانة",
        "demo-pending": "متبقي",
        "demo-completed": "مكتمل",
        "demo-priority-high": "أولوية قصوى",
        "demo-priority-med": "متوسطة",
        "demo-priority-low": "اعتيادي",
        "demo-title-insights": "رؤى ذكية",
        "demo-efficiency": "مؤشر الكفاءة",
        "demo-optimal": "حالة الأصول ممتازة",
        "demo-insight1": "استبدل شفرة ماكينة CNC خلال 15 ساعة تشغيل لتجنب أخطاء المعايرة والقطع.",
        "demo-insight2": "الوفورات الضريبية للإهلاك مقدرة بـ $12,400 للربع الثالث. جاهزة للتقديم."
    }
};

let currentLang = "en"; // Default LTR English layout

// --------------------------------------------------------------------------
// 2. Bilingual Translate Switches
// --------------------------------------------------------------------------
const langToggleBtn = document.getElementById("langToggle");

function updateLanguageUI() {
    const isAr = currentLang === "ar";
    document.documentElement.setAttribute("lang", currentLang);
    document.documentElement.setAttribute("dir", isAr ? "rtl" : "ltr");
    
    // Toggle button visual texts
    langToggleBtn.querySelector(".lang-text").textContent = isAr ? "English" : "العربية";
    
    // Switch DOM Texts
    document.querySelectorAll("[data-i18n]").forEach(el => {
        const key = el.getAttribute("data-i18n");
        if (isAr && translations.ar[key]) {
            el.textContent = translations.ar[key];
        } else {
            restoreEnglishText(el, key);
        }
    });

    // Translate placeholder attributes for input fields
    document.querySelectorAll("[data-i18n-placeholder]").forEach(input => {
        const key = input.getAttribute("data-i18n-placeholder");
        if (isAr && translations.ar[key]) {
            input.setAttribute("placeholder", translations.ar[key]);
        } else {
            restoreEnglishPlaceholder(input, key);
        }
    });

    // Adjust labels on floating nodes
    document.querySelectorAll(".floating-node").forEach(node => {
        const labelKey = node.getAttribute("data-i18n-label");
        const nodeTextEl = node.querySelector(".node-text");
        if (nodeTextEl) {
            if (isAr && translations.ar[labelKey]) {
                nodeTextEl.textContent = translations.ar[labelKey];
            } else {
                nodeTextEl.textContent = node.getAttribute("data-label");
            }
        }
    });

    // Refresh simulation views to align languages
    calculateDashboardMetrics();
    renderAssetsMobileList();
    populateAssetSelectOptions();
}

// Backup default english tags to allow clean roll-backs
const englishBackups = {};
const placeholderBackups = {};

function initLanguageBackups() {
    document.querySelectorAll("[data-i18n]").forEach(el => {
        const key = el.getAttribute("data-i18n");
        englishBackups[key] = el.textContent.trim();
    });
    document.querySelectorAll("[data-i18n-placeholder]").forEach(input => {
        const key = input.getAttribute("data-i18n-placeholder");
        placeholderBackups[key] = input.getAttribute("placeholder");
    });
}

function restoreEnglishText(el, key) {
    if (englishBackups[key]) {
        el.textContent = englishBackups[key];
    }
}

function restoreEnglishPlaceholder(input, key) {
    if (placeholderBackups[key]) {
        input.setAttribute("placeholder", placeholderBackups[key]);
    }
}

langToggleBtn.addEventListener("click", () => {
    currentLang = currentLang === "en" ? "ar" : "en";
    updateLanguageUI();
});

// --------------------------------------------------------------------------
// 3. Dark & Light Theme Switches
// --------------------------------------------------------------------------
const themeToggleBtn = document.getElementById("themeToggle");

function initTheme() {
    const savedTheme = localStorage.getItem("theme") || "light";
    document.documentElement.className = savedTheme;
    updateThemeIcon(savedTheme);
}

function updateThemeIcon(theme) {
    const icon = themeToggleBtn.querySelector("i");
    icon.className = theme === "dark" ? "fa-solid fa-sun" : "fa-solid fa-moon";
}

themeToggleBtn.addEventListener("click", () => {
    const nextTheme = document.documentElement.classList.contains("light") ? "dark" : "light";
    document.documentElement.className = nextTheme;
    localStorage.setItem("theme", nextTheme);
    updateThemeIcon(nextTheme);
});

// --------------------------------------------------------------------------
// 4. Hamburger mobile navigation panel toggle
// --------------------------------------------------------------------------
const mobileMenuBtn = document.getElementById("mobileMenuBtn");
const mobileNav = document.getElementById("mobileNav");

mobileMenuBtn.addEventListener("click", () => {
    const isOpen = mobileNav.style.display === "flex";
    mobileNav.style.display = isOpen ? "none" : "flex";
    mobileMenuBtn.querySelector("i").className = isOpen ? "fa-solid fa-bars" : "fa-solid fa-xmark";
});

mobileNav.querySelectorAll("a").forEach(link => {
    link.addEventListener("click", () => {
        mobileNav.style.display = "none";
        mobileMenuBtn.querySelector("i").className = "fa-solid fa-bars";
    });
});

// --------------------------------------------------------------------------
// 5. Phone slider showcase (Everything Section tabs mapping)
// --------------------------------------------------------------------------
const tabs = document.querySelectorAll(".showcase-tab");
const panels = document.querySelectorAll(".tab-content-panel");
const slides = document.querySelectorAll(".app-slide");
const dots = document.querySelectorAll(".slider-dots .dot");

function switchShowcaseSlide(index) {
    tabs.forEach(tab => tab.classList.toggle("active", tab.getAttribute("data-target") == index));
    panels.forEach(panel => panel.classList.toggle("active", panel.getAttribute("data-panel") == index));
    slides.forEach(slide => slide.classList.toggle("active", slide.getAttribute("data-slide") == index));
    dots.forEach(dot => dot.classList.toggle("active", dot.getAttribute("data-target") == index));
}

tabs.forEach(tab => {
    tab.addEventListener("click", () => {
        switchShowcaseSlide(tab.getAttribute("data-target"));
    });
});

dots.forEach(dot => {
    dot.addEventListener("click", () => {
        switchShowcaseSlide(dot.getAttribute("data-target"));
    });
});

// --------------------------------------------------------------------------
// 6. Screenshot Slides Carousel Showcase
// --------------------------------------------------------------------------
const carouselTrack = document.querySelector(".carousel-track-wrapper");
const carouselSlides = document.querySelectorAll(".carousel-slide");
const carouselDotsContainer = document.getElementById("carouselDots");
const carouselPrevBtn = document.getElementById("carouselPrevBtn");
const carouselNextBtn = document.getElementById("carouselNextBtn");
let carouselIndex = 0;

function updateCarouselPosition() {
    carouselTrack.style.transform = `translateX(-${carouselIndex * 100}%)`;
    carouselSlides.forEach((slide, idx) => slide.classList.toggle("active", idx === carouselIndex));
    carouselDotsContainer.querySelectorAll(".carousel-dot").forEach((dot, idx) => dot.classList.toggle("active", idx === carouselIndex));
}

carouselPrevBtn.addEventListener("click", () => {
    carouselIndex = (carouselIndex - 1 + carouselSlides.length) % carouselSlides.length;
    updateCarouselPosition();
});

carouselNextBtn.addEventListener("click", () => {
    carouselIndex = (carouselIndex + 1) % carouselSlides.length;
    updateCarouselPosition();
});

carouselDotsContainer.addEventListener("click", (e) => {
    if (e.target.classList.contains("carousel-dot")) {
        carouselIndex = parseInt(e.target.getAttribute("data-index"));
        updateCarouselPosition();
    }
});

// --------------------------------------------------------------------------
// 7. FAQs accordion panel triggers
// --------------------------------------------------------------------------
document.querySelectorAll(".faq-trigger").forEach(trigger => {
    trigger.addEventListener("click", () => {
        const parent = trigger.parentElement;
        const isActive = parent.classList.contains("active");
        
        document.querySelectorAll(".faq-item").forEach(item => {
            item.classList.remove("active");
            item.querySelector(".faq-response").style.maxHeight = null;
        });

        if (!isActive) {
            parent.classList.add("active");
            const response = parent.querySelector(".faq-response");
            response.style.maxHeight = response.scrollHeight + "px";
        }
    });
});

// --------------------------------------------------------------------------
// 8. Pricing Plan switcher toggles
// --------------------------------------------------------------------------
const pricingToggle = document.getElementById("pricingCycleToggle");
const labelMonthly = document.getElementById("billing-monthly");
const labelYearly = document.getElementById("billing-yearly");

const pricingData = {
    starter: { monthly: 29, yearly: 23 },
    pro: { monthly: 89, yearly: 71 }
};

pricingToggle.addEventListener("change", () => {
    const isYearly = pricingToggle.checked;
    labelMonthly.classList.toggle("active", !isYearly);
    labelYearly.classList.toggle("active", isYearly);
    
    document.getElementById("price-starter").textContent = isYearly ? pricingData.starter.yearly : pricingData.starter.monthly;
    document.getElementById("price-pro").textContent = isYearly ? pricingData.pro.yearly : pricingData.pro.monthly;
    
    const isAr = currentLang === "ar";
    const cycleText = isAr ? (isYearly ? " /سنوياً" : " /شهرياً") : (isYearly ? "/yr" : "/mo");
    document.getElementById("cycle-starter").textContent = cycleText;
    document.getElementById("cycle-pro").textContent = cycleText;
});

// --------------------------------------------------------------------------
// 9. Interactive Mobile App Simulation Engine — Faithful Replica
// --------------------------------------------------------------------------
let assets = [
    { id: 1, name: "CNC Milling Machine 5-Axis", category: "Machinery", cost: 85000, salvage: 5000, life: 10, age: 3, status: "Active", serviceDate: "2023-05-15" },
    { id: 2, name: "Mercedes Sprinter Cargo Van", category: "Vehicles", cost: 42000, salvage: 5000, life: 5, age: 2, status: "Active", serviceDate: "2024-03-10" },
    { id: 3, name: "Supermicro DB Cluster Node 1", category: "IT Hardware", cost: 12500, salvage: 1000, life: 4, age: 1, status: "Under Maintenance", serviceDate: "2025-06-20" },
    { id: 4, name: "MacBook Pro M3 Max 16\"", category: "IT Hardware", cost: 3200, salvage: 200, life: 3, age: 1.5, status: "Active", serviceDate: "2024-11-01" },
    { id: 5, name: "HQ Administration Building", category: "Buildings", cost: 1500000, salvage: 300000, life: 30, age: 5, status: "Active", serviceDate: "2021-01-10" }
];

let activities = [
    { title: "Asset QR checked", amount: "Verified", date: "2026-07-15", isGain: true },
    { title: "Asset created: CNC Milling Machine 5-Axis", amount: "+EGP 85,000", date: "2023-05-15", isGain: true },
    { title: "Asset created: Mercedes Sprinter Cargo Van", amount: "+EGP 42,000", date: "2024-03-10", isGain: true },
    { title: "Maintenance: Generator #12 Calibration", amount: "-EGP 500", date: "2026-07-14", isGain: false },
    { title: "Asset created: HQ Administration Building", amount: "+EGP 1,500,000", date: "2021-01-10", isGain: true }
];

function getAssetDepreciation(asset) {
    const annualDep = (asset.cost - asset.salvage) / asset.life;
    const accDep = annualDep * asset.age;
    return Math.min(accDep, asset.cost - asset.salvage);
}

function translateActivityDetails(title) {
    const isAr = currentLang === "ar";
    if (!isAr) return title;
    
    if (title.startsWith("Asset created: ")) {
        const name = title.substring("Asset created: ".length);
        return "تم إنشاء الأصل: " + name;
    }
    if (title.startsWith("Maintenance: ")) {
        const maint = title.substring("Maintenance: ".length);
        return "صيانة: " + translateCommonPhrases(maint);
    }
    return translateCommonPhrases(title);
}

function translateCommonPhrases(text) {
    const isAr = currentLang === "ar";
    if (!isAr) return text;
    
    switch (text) {
        case "Asset QR checked":
            return "تم فحص الـ QR للأصل";
        case "Asset retired":
            return "تم استبعاد الأصل";
        case "Routine Maintenance":
            return "صيانة دورية اعتيادية";
        case "Generator #12 Calibration":
            return "معايرة المولد رقم #12";
        default:
            return text;
    }
}

function calculateDashboardMetrics() {
    let totalGross = 0;
    let totalAccDep = 0;
    let activeCount = 0;
    let maintenanceCount = 0;
    let disposedCount = 0;

    assets.forEach(asset => {
        totalGross += asset.cost;
        totalAccDep += getAssetDepreciation(asset);
        
        if (asset.status === "Active") activeCount++;
        else if (asset.status === "Under Maintenance" || asset.status === "Maint") maintenanceCount++;
        else disposedCount++;
    });

    const netBookValue = totalGross - totalAccDep;
    const totalCount = assets.length;

    // Update Dashboard DOM texts
    const mTotal = document.getElementById("m-total-assets");
    if (mTotal) mTotal.textContent = totalCount;
    
    const mDonut = document.getElementById("m-donut-total");
    if (mDonut) mDonut.textContent = totalCount;
    
    const mGross = document.getElementById("m-gross-value");
    if (mGross) mGross.textContent = formatCurrencyValue(totalGross);
    
    const mDep = document.getElementById("m-dep-value");
    if (mDep) mDep.textContent = formatCurrencyValue(totalAccDep);
    
    const mNet = document.getElementById("m-net-value");
    if (mNet) mNet.textContent = formatCurrencyValue(netBookValue);

    // Legend / status counts
    const activeEl = document.getElementById("count-active");
    if (activeEl) activeEl.textContent = activeCount;
    
    const maintEl = document.getElementById("count-maint");
    if (maintEl) maintEl.textContent = maintenanceCount;
    
    const dispEl = document.getElementById("count-disposed");
    if (dispEl) dispEl.textContent = disposedCount;

    // Panel 2 elements if they exist
    const pActiveCount = document.getElementById("panel-active-count");
    if (pActiveCount) pActiveCount.textContent = activeCount;
    
    const pTotalVal = document.getElementById("total-value-panel");
    if (pTotalVal) pTotalVal.textContent = formatCompactCurrency(totalGross);

    // Render Dashboard Asset Tiles
    renderDashboardAssetTiles();

    // Render Dashboard Activities List
    renderDashboardActivities();
}

function formatCurrencyValue(value) {
    const isAr = currentLang === "ar";
    return (isAr ? "ج.م. " : "EGP ") + new Intl.NumberFormat(isAr ? "ar-EG" : "en-US", {
        maximumFractionDigits: 0
    }).format(value);
}

function formatCompactCurrency(value) {
    const isAr = currentLang === "ar";
    const prefix = isAr ? "ج.م. " : "EGP ";
    if (value >= 1000000) {
        return prefix + (value / 1000000).toFixed(2) + 'M';
    } else if (value >= 1000) {
        return prefix + (value / 1000).toFixed(0) + 'K';
    }
    return prefix + value.toString();
}

function renderDashboardAssetTiles() {
    const container = document.getElementById("dashboard-asset-tiles");
    if (!container) return;
    container.innerHTML = "";
    
    const isAr = currentLang === "ar";
    const displayAssets = assets.slice(0, 3);
    
    displayAssets.forEach((asset, index) => {
        const tile = document.createElement("div");
        tile.style.padding = "10px 12px";
        tile.style.display = "flex";
        tile.style.justifyContent = "space-between";
        tile.style.alignItems = "center";
        tile.style.borderBottom = index < displayAssets.length - 1 ? "1px solid #ECEFF1" : "none";
        
        const catTranslations = {
            "Machinery": isAr ? "آلات ومعدات" : "Machinery",
            "Vehicles": isAr ? "سيارات ومركبات" : "Vehicles",
            "IT Hardware": isAr ? "إلكترونيات وكمبيوتر" : "IT Hardware",
            "Buildings": isAr ? "عقارات ومباني" : "Buildings"
        };
        const displayCat = catTranslations[asset.category] || asset.category;
        
        const leftCol = document.createElement("div");
        leftCol.style.display = "flex";
        leftCol.style.flexDirection = "column";
        leftCol.style.flex = "1";
        leftCol.style.minWidth = "0";
        
        const nameText = document.createElement("span");
        nameText.style.fontWeight = "700";
        nameText.style.fontSize = "0.68rem";
        nameText.style.color = "#101828";
        nameText.style.overflow = "hidden";
        nameText.style.textOverflow = "ellipsis";
        nameText.style.whiteSpace = "nowrap";
        nameText.textContent = asset.name;
        
        const valText = document.createElement("span");
        valText.style.fontSize = "0.58rem";
        valText.style.color = "#667085";
        valText.style.marginTop = "2px";
        valText.textContent = isAr 
            ? `بقيمة ${formatCurrencyValue(asset.cost)}` 
            : `Valued at ${formatCurrencyValue(asset.cost)}`;
            
        leftCol.appendChild(nameText);
        leftCol.appendChild(valText);
        
        const rightCol = document.createElement("div");
        rightCol.style.display = "flex";
        rightCol.style.flexDirection = "column";
        rightCol.style.alignItems = "flex-end";
        rightCol.style.paddingLeft = "8px";
        
        const catText = document.createElement("span");
        catText.style.fontWeight = "700";
        catText.style.fontSize = "0.68rem";
        catText.style.color = "#1E3BEA";
        catText.textContent = displayCat;
        
        const dateText = document.createElement("span");
        dateText.style.fontSize = "0.58rem";
        dateText.style.color = "#667085";
        dateText.style.marginTop = "2px";
        dateText.textContent = asset.serviceDate || "2023-05-15";
        
        rightCol.appendChild(catText);
        rightCol.appendChild(dateText);
        
        tile.appendChild(leftCol);
        tile.appendChild(rightCol);
        container.appendChild(tile);
    });
}

function renderDashboardActivities() {
    const container = document.getElementById("dashboard-activities");
    if (!container) return;
    container.innerHTML = "";
    
    const isAr = currentLang === "ar";
    const displayActs = activities.slice(0, 5);
    
    displayActs.forEach((act, index) => {
        const tile = document.createElement("div");
        tile.style.padding = "8px 12px";
        tile.style.display = "flex";
        tile.style.justifyContent = "space-between";
        tile.style.alignItems = "center";
        tile.style.borderBottom = index < displayActs.length - 1 ? "1px solid #ECEFF1" : "none";
        
        const leftCol = document.createElement("div");
        leftCol.style.display = "flex";
        leftCol.style.flexDirection = "column";
        leftCol.style.flex = "1";
        leftCol.style.minWidth = "0";
        
        const titleText = document.createElement("span");
        titleText.style.fontWeight = "700";
        titleText.style.fontSize = "0.62rem";
        titleText.style.color = "#101828";
        titleText.style.overflow = "hidden";
        titleText.style.textOverflow = "ellipsis";
        titleText.style.whiteSpace = "nowrap";
        titleText.textContent = translateActivityDetails(act.title);
        
        const dateText = document.createElement("span");
        dateText.style.fontSize = "0.54rem";
        dateText.style.color = "#667085";
        dateText.style.marginTop = "2px";
        dateText.textContent = act.date;
        
        leftCol.appendChild(titleText);
        leftCol.appendChild(dateText);
        
        const rightCol = document.createElement("div");
        rightCol.style.fontSize = "0.62rem";
        rightCol.style.fontWeight = "800";
        
        let color = "#101828";
        if (act.amount === "Verified" || act.amount === "تم التحقق") {
            color = "#1BA462";
            rightCol.textContent = isAr ? "تم التحقق" : "Verified";
        } else if (act.isGain) {
            color = "#1E3BEA";
            rightCol.textContent = act.amount;
        } else {
            color = "#FF4D4F";
            rightCol.textContent = act.amount;
        }
        
        rightCol.style.color = color;
        
        tile.appendChild(leftCol);
        tile.appendChild(rightCol);
        container.appendChild(tile);
    });
}

function addConsoleDiagnostic(message, type = "info") {
    const container = document.getElementById("diagnosticsLogs");
    if (!container) return;
    const time = new Date().toTimeString().split(' ')[0];
    const log = document.createElement("div");
    log.className = `diag-line ${type}`;
    log.innerHTML = `<span class="d-time">[${time}]</span> <span>${message}</span>`;
    container.appendChild(log);
    container.scrollTop = container.scrollHeight;
}

// --------------------------------------------------------------------------
// 10. Navigating Tabs inside Simulated Mobile Phone
// --------------------------------------------------------------------------
const phoneNavItems = document.querySelectorAll(".phone-nav-bar .phone-nav-item");
const phoneAppPanels = document.querySelectorAll(".demo-phone-panel");

phoneNavItems.forEach(item => {
    item.addEventListener("click", () => {
        const targetPanelId = item.getAttribute("data-target-panel");
        
        phoneNavItems.forEach(nav => nav.classList.toggle("active", nav === item));
        phoneAppPanels.forEach(panel => panel.classList.toggle("active", panel.id === `panel-${targetPanelId}`));

        const isAr = currentLang === "ar";
        const panelLogNames = {
            dashboard: isAr ? "الشاشة الرئيسية" : "Dashboard UI",
            assets: isAr ? "قائمة الأصول الميدانية" : "Assets Catalog List",
            register: isAr ? "تسجيل أصل ميداني جديد" : "Asset Registration Form",
            depreciation: isAr ? "محرك حساب الإهلاكات" : "Depreciation Engine View"
        };
        addConsoleDiagnostic(isAr ? `فتح المستخدم: ${panelLogNames[targetPanelId]}` : `User opened: ${panelLogNames[targetPanelId]}`, "info");

        if (targetPanelId === "assets") {
            renderAssetsMobileList();
        } else if (targetPanelId === "depreciation") {
            populateAssetSelectOptions();
        }
    });
});

// Render the assets list inside the mobile catalog view
const assetsMobileList = document.getElementById("assetsMobileList");
const mobileSearchInput = document.getElementById("assetSearchInput");
const mobileCategoryFilter = document.getElementById("categoryFilter");

function renderAssetsMobileList() {
    if (!assetsMobileList) return;
    
    const query = mobileSearchInput.value.toLowerCase();
    const filter = mobileCategoryFilter.value;
    const isAr = currentLang === "ar";

    assetsMobileList.innerHTML = "";

    const filtered = assets.filter(asset => {
        const matchesQuery = asset.name.toLowerCase().includes(query) || asset.category.toLowerCase().includes(query);
        const matchesFilter = filter === "all" || asset.category === filter;
        return matchesQuery && matchesFilter;
    });

    if (filtered.length === 0) {
        assetsMobileList.innerHTML = `<div class="text-center text-muted" style="font-size: 0.65rem; padding: 20px 0;">${isAr ? "لا توجد أصول مطابقة" : "No matching assets."}</div>`;
        return;
    }

    filtered.forEach(asset => {
        const card = document.createElement("div");
        card.className = "mobile-card-item";
        
        const netValue = asset.cost - getAssetDepreciation(asset);
        
        let iconClass = "fa-solid fa-cube";
        if (asset.category === "Machinery") iconClass = "fa-solid fa-industry";
        else if (asset.category === "Vehicles") iconClass = "fa-solid fa-truck";
        else if (asset.category === "IT Hardware") iconClass = "fa-solid fa-server";
        else if (asset.category === "Buildings") iconClass = "fa-solid fa-warehouse";

        const catTranslations = {
            "Machinery": "آلات ومعدات",
            "Vehicles": "سيارات ومركبات",
            "IT Hardware": "أجهزة تكنولوجيا",
            "Buildings": "عقارات ومباني"
        };
        const displayCat = isAr ? (catTranslations[asset.category] || asset.category) : asset.category;

        const statusClass = asset.status === "Active" ? "status-active" : "status-maint";
        const displayStatus = isAr ? (asset.status === "Active" ? "نشط" : "صيانة") : (asset.status === "Active" ? "Active" : "Maint");

        card.innerHTML = `
            <div class="m-card-icon"><i class="${iconClass}"></i></div>
            <div class="m-card-info">
                <span class="m-card-name">${asset.name}</span>
                <span class="m-card-details">${displayCat} | Net: ${formatCurrencyValue(netValue)}</span>
            </div>
            <span class="item-status ${statusClass}">${displayStatus}</span>
        `;
        assetsMobileList.appendChild(card);
    });
}

if (mobileSearchInput) mobileSearchInput.addEventListener("input", renderAssetsMobileList);
if (mobileCategoryFilter) mobileCategoryFilter.addEventListener("change", renderAssetsMobileList);

// --------------------------------------------------------------------------
// 11. Handling Register Asset Form
// --------------------------------------------------------------------------
const registerForm = document.getElementById("registerAssetForm");

if (registerForm) {
    registerForm.addEventListener("submit", (e) => {
        e.preventDefault();
        const isAr = currentLang === "ar";

        const name = document.getElementById("reg-name").value;
        const category = document.getElementById("reg-category").value;
        const cost = parseFloat(document.getElementById("reg-cost").value);
        const salvage = parseFloat(document.getElementById("reg-salvage").value);
        const life = parseInt(document.getElementById("reg-life").value);
        const status = document.getElementById("reg-status").value;

        if (salvage >= cost) {
            alert(isAr ? "خطأ: لا يمكن أن تكون قيمة الخردة أكبر من أو تساوي التكلفة." : "Error: Salvage value cannot exceed or equal cost.");
            return;
        }

        const newId = assets.length > 0 ? Math.max(...assets.map(a => a.id)) + 1 : 1;
        const newAsset = {
            id: newId,
            name: name,
            category: category,
            cost: cost,
            salvage: salvage,
            life: life,
            age: 0,
            status: status,
            serviceDate: new Date().toISOString().split('T')[0]
        };

        assets.unshift(newAsset);
        
        // Add activity log
        activities.unshift({
            title: `Asset created: ${name}`,
            amount: "+" + formatCurrencyValue(cost),
            date: new Date().toISOString().split('T')[0],
            isGain: true
        });

        calculateDashboardMetrics();
        registerForm.reset();

        addConsoleDiagnostic(isAr 
            ? `[قاعدة البيانات] تم إضافة الأصل "${name}" بنجاح بتكلفة ${formatCurrencyValue(cost)}` 
            : `[DB] Added asset "${name}" successfully with cost ${formatCurrencyValue(cost)}`, 
            "success"
        );

        setTimeout(() => {
            document.querySelector(".phone-nav-bar [data-target-panel='assets']").click();
        }, 1000);
    });
}

// --------------------------------------------------------------------------
// 12. Depreciation Calculator
// --------------------------------------------------------------------------
const depAssetSelect = document.getElementById("dep-asset-select");
const depMethodSelect = document.getElementById("dep-method-select");
const btnCalculateDep = document.getElementById("btnCalculateDepreciation");
const deprScheduleBody = document.getElementById("depreciationScheduleBody");

function populateAssetSelectOptions() {
    if (!depAssetSelect) return;
    depAssetSelect.innerHTML = "";
    assets.forEach(asset => {
        const option = document.createElement("option");
        option.value = asset.id;
        option.textContent = `${asset.name} (${formatCurrencyValue(asset.cost)})`;
        depAssetSelect.appendChild(option);
    });
}

if (btnCalculateDep) {
    btnCalculateDep.addEventListener("click", () => {
        const assetId = parseInt(depAssetSelect.value);
        const method = depMethodSelect.value;
        const isAr = currentLang === "ar";

        const asset = assets.find(a => a.id === assetId);
        if (!asset) return;

        deprScheduleBody.innerHTML = "";

        const cost = asset.cost;
        const salvage = asset.salvage;
        const life = asset.life;
        let currentBookValue = cost;
        let accumulatedDep = 0;

        addConsoleDiagnostic(isAr
            ? `[محاسبة] حساب إهلاك "${asset.name}" بطريقة ${method === "straight-line" ? "القسط الثابت" : "الرصيد المتناقص"}`
            : `[Accounting] Computed depreciation for "${asset.name}" using ${method === "straight-line" ? "Straight-line" : "Double-declining"}`,
            "info"
        );

        if (method === "straight-line") {
            const annualExpense = (cost - salvage) / life;
            
            for (let year = 1; year <= life; year++) {
                const startVal = currentBookValue;
                let expense = annualExpense;
                
                if (currentBookValue - expense < salvage) {
                    expense = currentBookValue - salvage;
                }

                accumulatedDep += expense;
                currentBookValue = cost - accumulatedDep;

                appendMobileScheduleRow(year, startVal, expense, currentBookValue);
            }
        } else {
            const rate = 2 / life;
            
            for (let year = 1; year <= life; year++) {
                const startVal = currentBookValue;
                let expense = startVal * rate;
                
                if (currentBookValue - expense < salvage || year === life) {
                    expense = currentBookValue - salvage;
                }
                if (expense < 0) expense = 0;

                accumulatedDep += expense;
                currentBookValue = cost - accumulatedDep;

                appendMobileScheduleRow(year, startVal, expense, currentBookValue);
            }
        }
    });
}

function appendMobileScheduleRow(year, beginningValue, expense, endingValue) {
    if (!deprScheduleBody) return;
    const row = document.createElement("div");
    row.className = "mobile-dep-row";
    
    const isAr = currentLang === "ar";
    
    row.innerHTML = `
        <span class="dep-year-lbl">${isAr ? "سنة" : "Yr"} ${year}</span>
        <span>${formatCompactCurrency(beginningValue)}</span>
        <span class="dep-exp-lbl">-${formatCompactCurrency(expense)}</span>
        <span class="dep-net-lbl">${formatCompactCurrency(endingValue)}</span>
    `;
    deprScheduleBody.appendChild(row);
}

// --------------------------------------------------------------------------
// 13. Application Initialization Entry Point
// --------------------------------------------------------------------------
window.addEventListener("DOMContentLoaded", () => {
    initLanguageBackups();
    initTheme();

    // Auto slide onboarding preview screens (made safe if element doesn't exist)
    let autoplayInterval = setInterval(() => {
        const activeSlide = document.querySelector(".app-slide.active");
        if (!activeSlide) return;
        let nextIndex = parseInt(activeSlide.getAttribute("data-slide")) + 1;
        if (nextIndex > 5) nextIndex = 1;
        switchShowcaseSlide(nextIndex);
    }, 6000);

    const stopAutoplay = () => clearInterval(autoplayInterval);
    if (tabs) tabs.forEach(t => t.addEventListener("click", stopAutoplay));
    if (dots) dots.forEach(d => d.addEventListener("click", stopAutoplay));

    calculateDashboardMetrics();
});
