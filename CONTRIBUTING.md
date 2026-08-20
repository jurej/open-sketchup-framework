# Contributing to Open SketchUp Framework

Thank you for your interest in helping make the SketchUp plugin ecosystem better!

---

## Ways to Contribute

### 1. Give Feedback (Easiest)

- Open a GitHub Issue with your thoughts on the approach
- Comment on the SketchUp Developer Forum thread
- Share what problems you face with the current plugin ecosystem

### 2. Suggest Helpers

What utility code do you find yourself writing (or asking AI to write) in every plugin? Examples:

- Geometry calculations (bounding box helpers, distance utilities)
- Layer/Tag management
- Component definition lookups
- Observer patterns
- HTML dialog templates

Open an issue with:
- What the helper does
- A code snippet of how you currently do it
- Why it belongs in a shared utility

### 3. Review the Code

Look at `src/open_sketchup_helpers.rb` and the examples. Consider:
- Are there bugs or edge cases?
- Is anything non-idiomatic?
- Could anything be simpler?
- Is anything missing that you'd expect?

### 4. Contribute Capability Definitions

Help define the "vocabulary" of standard capabilities:
- What should the common capability names be?
- What arguments should they accept?
- What should they return?

### 5. Test with AI Tools

Try using the `AGENTS.md` file with your preferred AI tool:
- Does it generate correct code?
- What mistakes does the AI still make?
- What additional context would help?

### 6. Write Documentation

- Tutorials for specific workflows
- Translations into other languages
- Video walkthroughs

---

## Code Contribution Guidelines

### For the Helpers File (src/open_sketchup_helpers.rb)

- Keep it under 300 lines total
- Every method must have a comment explaining usage
- No external dependencies (only SketchUp Ruby API)
- Must be safe to copy into any namespace
- Test in SketchUp before submitting (at least manually)

### For Examples

- Must be complete, runnable plugins
- Must follow all AGENTS.md conventions
- Include a brief README explaining what the example demonstrates

### For Documentation

- Write for two audiences: AI vibe coders (no Ruby knowledge) and experienced developers
- Use concrete examples, not abstract descriptions
- Keep it concise — people skim

---

## Process

1. **Open an issue first** to discuss your idea before writing code
2. **Fork the repo** and create a feature branch
3. **Make your changes** following the guidelines above
4. **Open a Pull Request** with a clear description of what and why
5. **Respond to feedback** from maintainers and community

---

## Code of Conduct

- Be welcoming to newcomers (including vibe coders who don't know Ruby)
- Be respectful of different experience levels and approaches
- Focus on constructive feedback ("Here's how to improve it" not "This is wrong")
- Remember: the goal is to make the whole ecosystem better for everyone

---

## Questions?

Open an issue with the label "question" or ask on the forum thread.
