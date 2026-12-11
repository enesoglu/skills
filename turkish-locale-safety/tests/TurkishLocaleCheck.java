// Run: java tests/TurkishLocaleCheck.java   (JDK 11+, no build step)
// Shows the "default locale" trap: the same code passes on an en_US machine and breaks on tr_TR.
import java.text.Collator;
import java.util.*;

public class TurkishLocaleCheck {
  static int failures = 0;
  static void check(String name, boolean ok) {
    System.out.println((ok ? "ok   " : "FAIL ") + name);
    if (!ok) failures++;
  }
  enum Mode { TITLE, INFO }

  public static void main(String[] args) {
    Locale tr = Locale.forLanguageTag("tr-TR");
    Locale.setDefault(tr); // what a Turkish developer machine or server looks like

    // Traps: default-locale methods turn machine text into Turkish.
    check("trap: \"TITLE\".toLowerCase() on tr JVM is not \"title\"", !"TITLE".toLowerCase().equals("title"));
    check("trap: \"id\".toUpperCase() on tr JVM is not \"ID\"", !"id".toUpperCase().equals("ID"));
    boolean enumBroke;
    try { Mode.valueOf("title".toUpperCase()); enumBroke = false; } catch (IllegalArgumentException e) { enumBroke = true; }
    check("trap: Mode.valueOf(\"title\".toUpperCase()) throws on tr JVM", enumBroke);
    check("trap: String.format(\"%.2f\") writes a decimal comma on tr JVM", String.format("%.2f", 3.14).equals("3,14"));
    check("trap: equalsIgnoreCase treats ı and i as equal", "ı".equalsIgnoreCase("i"));

    // Fixes.
    check("fix: machine text uses Locale.ROOT", "TITLE".toLowerCase(Locale.ROOT).equals("title"));
    check("fix: enum lookup with Locale.ROOT", Mode.valueOf("title".toUpperCase(Locale.ROOT)) == Mode.TITLE);
    check("fix: numbers for files/SQL use Locale.ROOT", String.format(Locale.ROOT, "%.2f", 3.14).equals("3.14"));
    check("fix: Turkish text uses tr locale (IRMAK -> ırmak)", "IRMAK".toLowerCase(tr).equals("ırmak"));
    check("fix: Turkish text uses tr locale (istanbul -> İSTANBUL)", "istanbul".toUpperCase(tr).equals("İSTANBUL"));

    List<String> words = new ArrayList<>(List.of("zeytin", "çay", "armut", "ışık", "ilaç", "cam"));
    Collections.sort(words);
    check("trap: Collections.sort puts ç and ı after z", words.equals(List.of("armut", "cam", "ilaç", "zeytin", "çay", "ışık")));
    words.sort(Collator.getInstance(tr));
    check("fix: Collator.getInstance(tr) gives Turkish order", words.equals(List.of("armut", "cam", "çay", "ışık", "ilaç", "zeytin")));

    System.out.println(failures == 0 ? "\nall checks passed" : "\n" + failures + " check(s) failed");
    System.exit(failures == 0 ? 0 : 1);
  }
}
